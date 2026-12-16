;; Turn a snapshot back into a program. No calls to the interpreter occur
;; in the resulting term. For a request, x stands for the next answer.
(define (value-term v)
  (cond
    [(and (vector? v) (eq? 'closure (vector-ref v 0)))
     (close-term (vector-ref v 1) (vector-ref v 2))]
    [(and (vector? v) (eq? 'builtin (vector-ref v 0)))
     (fold-left (lambda (f arg) (list 'app f (value-term arg)))
                (list 'prim (list 'quote (vector-ref v 1))) (vector-ref v 2))]
    [(pair? v) `(app (app (prim (quote cons)) ,(value-term (car v))) ,(value-term (cdr v)))]
    [(portable? v) (list 'quote v)]
    [else (error 'value-term "cannot embed a local value")]))
(define (close-term term env)
  (fold-right (lambda (binding code)
                (list 'app (list 'fun #f (car binding) code) (value-term (cdr binding))))
              term (restrict env (free term))))
(define (unwind term k)
  (fold-left
    (lambda (t frame)
      (case (car frame)
        [(primitive) (list 'prim t)]
        [(operator) (list 'app t (close-term (cadr frame) (caddr frame)))]
        [(argument) (list 'app (value-term (cadr frame)) t)]
        [(branch) (list 'if t (close-term (cadr frame) (cadddr frame))
                         (close-term (caddr frame) (cadddr frame)))]
        [else (error 'unwind "bad frame" frame)]))
    term k))
(define (rest-term state)
  (case (car state)
    [(ev) (unwind (close-term (cadr state) (caddr state)) (cadddr state))]
    [(return) (unwind (value-term (cadr state)) (caddr state))]
    [(need) (unwind 'x (cadddr state))]
    [(done) (value-term (cadr state))]
    [else (error 'rest-term "bad state")]))
(define (specialize-rest state)
  ;; The argument of a suspended program has the same contract as answer.
  (let ([facts (if (and (eq? (car state) 'need) (eq? (cadr state) 'random))
                   (list (cons 'x (cons 0 (- (caddr state) 1)))) '())])
    (collapse-with-facts (rest-term state) facts '())))

(define (inspect-state s)
  (define (stack k) (list 'stack (map car k)))
  (case (car s)
    [(done) (list 'done (cadr s))]
    [(need) (list 'waiting (cadr s) (caddr s) (stack (cadddr s)))]
    [(return) (list 'return (cadr s) (stack (caddr s)))]
    [(ev) (list 'evaluating (cadr s) (cons 'bound (map car (caddr s))) (stack (cadddr s)))]))
