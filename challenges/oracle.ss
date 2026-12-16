;; A direct evaluator for the benchmark's pure, first-order programs.
;; It shares the syntax lowering, but no discovery rules, generated code,
;; runtime data structures or step accounting. Memoize calls by argument
;; identity so even exponential originals can supply answers at scale.
(define (reference-eval defs batch? args)
  (define tables (map (lambda (d) (cons (car d) (make-eqv-hashtable))) defs))
  (define absent (gensym))
  (define (memo table vs run)
    (let* ([k (car vs)] [cached (hashtable-ref table k absent)])
      (cond [(pair? (cdr vs))
             (let ([sub (if (eq? cached absent) (make-eqv-hashtable) cached)])
               (when (eq? cached absent) (hashtable-set! table k sub))
               (memo sub (cdr vs) run))]
            [(not (eq? cached absent)) cached]
            [else (let ([r (run)]) (hashtable-set! table k r) r)])))
  (define (invoke d vals)
    (memo (cdr (assq (car d) tables)) vals
          (lambda () (walk (caddr d) (map cons (cadr d) vals)))))
  (define (walk e env)
    (cond [(symbol? e) (cdr (assq e env))]
          [(not (pair? e)) e]
          [(eq? (car e) 'if) (walk (if (walk (cadr e) env) (caddr e) (cadddr e)) env)]
          [(eq? (car e) 'let)
           (walk (caddr e) (fold-left (lambda (rho b) (cons (cons (car b) (walk (cadr b) rho)) rho))
                                      env (cadr e)))]
          [else
           (let ([vs (map (lambda (t) (walk t env)) (cdr e))])
             (cond [(assq (car e) defs) => (lambda (f) (invoke f vs))]
                   [else
                    (apply (case (car e)
                             [(+) +] [(-) -] [(*) *] [(<) <] [(=) =] [(min) min] [(max) max]
                             [(null?) null?] [(pair?) pair?] [(number?) number?]
                             [(car) car] [(cdr) cdr] [(cons) cons] [(length) length]
                             [else (error 'reference "unrecognized operation" e)]) vs)]))]))
  (let ([entry (car (last-pair defs))])
    (if batch? (map (lambda (k) (invoke entry (list (car args) k))) (cadr args))
        (invoke entry args))))
