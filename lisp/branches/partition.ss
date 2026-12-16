;; Specialize a recursive worker on the register values queried by
;; conditionals. Each reachable tuple is a separate component. Numerical
;; arguments outside that tuple stay symbolic. A non-finite partition
;; or a guard on future input in a state update is a discovery miss.
(define-record-type choice-edge (fields from to guard updates))
(define-record-type choice-model (fields vars controls states initial op goals edges))

(define (choice-polynomial expr)
  (cond [(exact-real? expr) (branch-limit (pconst expr))]
        [(symbol? expr) (pvar expr)]
        [(and (pair? expr) (memq (car expr) '(+ - *)) (= 3 (length expr)))
         (branch-limit ((case (car expr) [(+) p+] [(-) p-] [(*) branch-product])
                        (choice-polynomial (cadr expr)) (choice-polynomial (caddr expr))))]
        [else (branch-bad "expected a polynomial" expr)]))

(define (choice-model-of defs)
  (unless (= 2 (length defs)) (branch-bad "expected a worker and an entry" 'worker))
  (let* ([worker (car defs)] [entry (cadr defs)] [args (cadr worker)]
         [start (caddr entry)] [vars (map (lambda (i) (string->symbol (format "r~d" i)))
                                         (iota (length (cdr args))))]
         [controls '()] [states '()] [edges '()] [goals '()] [op #f])
    (define (bad e) (branch-bad "unsupported partitioned choice" e))
    (define (unfold live? values)
      (define (project name x)
        (unless (equal? x '#(input)) (bad name))
        (case name
          [(null?) (not live?)] [(pair?) live?]
          [(car) (if live? 'item (bad name))] [(cdr) (if live? '#(rest) (bad name))]
          [else (bad name)]))
      (define (call f xs)
        (unless (and live? (eq? f worker) (equal? (car xs) '#(rest))
                     (for-all struct-number? (cdr xs))) (bad xs))
        (cons 'read (cdr xs)))
      (struct-unfold defs worker (cons '#(input) values) project call))
    (define (find-tests e)
      (when (pair? e)
        (when (eq? (car e) 'if)
          (for-each (lambda (v)
                      (when (and (index-occurs? v (cadr e)) (not (memq v controls)))
                        (set! controls (cons v controls)))) vars))
        (for-each find-tests (cdr e))))
    (define (project-state args)
      (let ([env (map cons vars args)])
        (map (lambda (v)
               (let ([x (lookup v env)])
                 (unless (exact-real? x) (bad 'nonconstant-control))
                 x)) controls)))
    (define (intern! state)
      (let ([old (member state states)])
        (if old (- (length states) (length old))
            (let ([id (length states)])
              (when (>= id 8) (bad 'too-many-control-states))
              (set! states (append states (list state))) id))))
    (define (walk e from guard)
      (unless (pair? e) (bad e))
      (case (car e)
        [(if)
         (let ([test (cadr e)])
           (unless (and (pair? test) (memq (car test) '(< =)))
             (bad test))
           (for-each (lambda (a)
                       (unless (for-all (lambda (t) (for-all (lambda (v) (eq? v 'item)) (car t)))
                                        (choice-polynomial a)) (bad a))) (cdr test))
           (walk (caddr e) from (if (eq? guard #t) test (list 'if guard test #f)))
           (walk (cadddr e) from (list 'if guard (list 'if test #f #t) #f)))]
        [(+ min max)
         (when (and op (not (eq? op (car e)))) (bad 'mixed-operators))
         (set! op (car e))
         (for-each (lambda (a) (walk a from guard)) (cdr e))]
        [(read)
         (when (>= (length edges) 64) (bad 'edge-limit))
         (let ([to (intern! (project-state (cdr e)))])
           (set! edges (cons (make-choice-edge from to guard (map choice-polynomial (cdr e))) edges)))]
        [else (bad e)]))
    (unless (and (<= 1 (length vars) 8) (list? start) (= (length start) (+ 1 (length args)))
                 (eq? (car start) (car worker)) (eq? (cadr start) (caadr entry))
                 (for-all exact-real? (cddr start))) (bad 'entry))
    (find-tests (unfold #f vars))
    (find-tests (unfold #t vars))
    (intern! (project-state (cddr start)))
    (let loop ([i 0])
      (when (< i (length states))
        (let* ([env (map cons controls (list-ref states i))]
               [values (map (lambda (v) (cond [(assq v env) => cdr] [else v])) vars)])
          (set! goals (cons (choice-polynomial (unfold #f values)) goals))
          (walk (unfold #t values) i #t)
          (loop (+ i 1)))))
    (unless op (bad 'no-choices))
    (make-choice-model vars controls states (cddr start) op (reverse goals) (reverse edges))))
