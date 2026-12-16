;; Shared scoring and inputs for the portfolio and isolated compilers.
(define (growth-ok? goal costs)
  (case goal
    [(cubic) (and (<= (cadr costs) (* 92/10 (car costs))) (<= (caddr costs) (* 92/10 (cadr costs))))]
    [(linear n-log-n square) (within-target? goal costs)]
    [else (error 'tiers "unknown growth target" goal)]))

(define (measure-task t compile-source)
  (define name (task-name t))
  (define kind (task-kind t))
  (define goal (task-goal t))
  (define src (task-source t))
  (define defs (struct-definitions src (if (binary-task? kind) 2 1)))
  (define orig (original-challenge src kind))
  (define plan (compile-source src))
  (define code (and plan (caddr plan)))
  (define (ref args) (reference-eval defs (query-batch? kind) args))
  (define (check who got want args)
    (unless (equal? got want) (error name "wrong result" who got want args)))
  (define (expected args n)
    (cond [(pilot? t) (challenge-answer name n)]
          ;; Memoizing individual register histories is prohibitively
          ;; expensive. Check the algebraic oracle on small cases first.
          [(memq name '(rotating-ledgers subset-dispersion skip-switch)) (tier-answer t args)]
          [else (ref args)]))
  (define (work args n)
    (let ([r (challenge-work code args)])
      (check 'generated (car r) (expected args n) args)
      (cadr r)))
  (define (sweep seed) (map (lambda (n) (work (tier-args t n seed) n)) '(32 64 128)))
  (define samples
    (if (eq? (task-cohort t) 'new)
        (append (tier-samples t) (extra-samples name) (exhaustive-samples (task-profile t)))
        (tier-samples t)))
  (define n (task-n t))
  (define shared (tier-args t n 0))
  (define original (challenge-work orig shared))
  (define before (cadr original))
  (for-each
    (lambda (args)
      (let ([want (ref args)])
        (when (eq? 'new (task-cohort t)) (check 'specification (tier-answer t args) want args))
        (check 'original (guest-result (apply guest-call orig args)) want args)
        (when code (check 'generated (guest-result (apply guest-call code args)) want args))))
    samples)
  (check 'shared (car original) (expected shared n) shared)
  (when (and (getenv "CHALLENGE") (equal? (getenv "CHALLENGE") (symbol->string name)))
    (when (task-spec t) (display (task-spec t)) (newline))
    (pretty-print src)
    (when (and plan (eq? (car plan) 'base)) (pretty-print ((cadddr plan))))
    (when code (pretty-print code)))
  (let* ([after (and code (work shared n))]
         [sweeps (if code (map sweep (if (pilot? t) '(0) '(0 1))) '())]
         [status (cond [(not code) 'declined]
                       [(not (for-all (lambda (v) (growth-ok? goal v)) sweeps)) 'growth-miss]
                       [(< after before) 'win] [else 'no-saving])])
    (list name (task-cohort t) (task-tier t) (task-family t) (task-profile t) goal
          n before after (and plan (car plan)) (and plan (cadr plan)) status (length samples) sweeps)))
