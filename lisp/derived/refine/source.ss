;; Pure scalar equations over one immutable input. Suffixes become
;; offsets into a shared input array. A unification variable per formal
;; prevents treating an arbitrary computed number as a list position.
(define (rf-name prefix i) (string->symbol (format "~a~d" prefix i)))
(define (rf-field info k) (cadr (assq k info)))
(define (rf-source defs)
  (define fresh 0)
  (define sites '())
  (define (next!) (set! fresh (add1 fresh)) fresh)
  (define (root b) (if (and (box? b) (unbox b)) (root (unbox b)) b))
  (define (same! x y)
    (let ([a (root x)] [b (root y)])
      (cond [(eq? a b) (void)] [(box? a) (set-box! a b)] [(box? b) (set-box! b a)]
            [else (rec-reject "inconsistent scalar and suffix uses" (list a b))])))
  (define env
    (map (lambda (d i)
           (list (car d) i (map (lambda (_) (box #f)) (cadr d)) (box #f))) defs (iota (length defs))))
  (define (lower d fn)
    (define (walk e rho)
      (define (sub t) (walk t rho))
      (cond
        [(symbol? e) (let ([b (assq e rho)]) (derive-require b "unbound operand") (cdr b))]
        [(boolean? e) (cons 'bool e)]
        [(exact-real? e) (cons 'number e)]
        [(derive-form? e 'if 3)
         (let* ([q (sub (cadr e))] [a (sub (caddr e))] [b (sub (cadddr e))])
           (same! 'bool (car q)) (same! (car a) (car b))
           (cons (car a) (list 'if (cdr q) (cdr a) (cdr b))))]
        [(derive-form? e 'let 2)
         (let bind ([bs (cadr e)] [rho rho])
           (if (null? bs) (walk (caddr e) rho)
               (let* ([x (caar bs)] [v (walk (cadar bs) rho)] [name (rf-name 'v (next!))]
                      [b (bind (cdr bs) (cons (cons x (cons (car v) name)) rho))])
                 (derive-require (not (or (assq x env) (eq? x 'length))) "shadowed function")
                 (cons (car b) (list 'bind name (cdr v) (cdr b))))))]
        [else
         (derive-require (and (pair? e) (symbol? (car e))) "unsupported equation")
         (let* ([op (car e)] [args (map sub (cdr e))] [vs (map cdr args)] [f (assq op env)])
           (cond
             [f
              (derive-require (and (<= (cadr f) (cadr fn)) (= (length args) (length (caddr f))))
                              "invalid call")
              (for-each same! (map car args) (caddr f))
              (let ([site (next!)])
                (set! sites (cons (list site (cadr f) vs) sites))
                (cons (cadddr f) (list 'call site (cadr f) vs)))]
             [(memq op '(car cdr pair? null? length))
              (derive-require (= (length vs) 1) "projection arity")
              (same! (caar args) 'cursor)
              (let ([x (car vs)])
                (case op
                  [(car) (cons 'number (list 'array-ref 'data x))]
                  [(cdr) (cons 'cursor (list '+ x 1))]
                  [(length) (cons 'number (list '- 'size x))]
                  [(null?) (cons 'bool (list '= x 'size))]
                  [(pair?) (cons 'bool (list '< x 'size))]))]
             [else
              (derive-require (and (memq op '(+ - * min max = < bits-and bits-or)) (= 2 (length vs)))
                              "outside pure scalar grammar")
              (for-each (lambda (v) (same! (car v) 'number)) args)
              (cons (if (memq op '(< =)) 'bool 'number) (cons op vs))]))]))
    (let* ([names (map (lambda (i) (rf-name 'a i)) (iota (length (cadr d))))]
           [r (walk (caddr d) (map (lambda (x b v) (cons x (cons b v))) (cadr d) (caddr fn) names))])
      (same! (car r) (cadddr fn))
      (list (cadr fn) names (cdr r))))
  (let ([entry (car (last-pair env))])
    (derive-require (and (= 1 (length (caddr entry))) (<= (length defs) 10)) "expected unary list entry")
    (same! (car (caddr entry)) 'cursor)
    (let ([eqs (map lower defs env)])
      (for-each
        (lambda (f)
          (derive-require (and (<= (length (caddr f)) 20)
                               (for-all (lambda (v) (memq (root v) '(number cursor))) (caddr f))
                               (memq (root (cadddr f)) '(number cursor bool))) "unknown data shape")) env)
      (derive-require (memq (root (cadddr entry)) '(number bool)) "result is not scalar")
      (list eqs (reverse sites)))))

;; Least dependency closure. Dropping a loop-carried argument requires
;; that it cannot influence a test, an answer or another live argument.
;; This check concerns terminating pure, well-defined source executions.
(define (rf-dependencies eqs)
  (define (deps t rho masks)
    (cond [(symbol? t) (cond [(assq t rho) => cdr] [else '()])]
          [(not (pair? t)) '()]
          [(eq? (car t) 'bind)
           (deps (cadddr t) (cons (cons (cadr t) (deps (caddr t) rho masks)) rho) masks)]
          [(eq? (car t) 'call)
           (apply union (map (lambda (j) (deps (list-ref (cadddr t) j) rho masks))
                             (list-ref masks (caddr t))))]
          [else (apply union (map (lambda (x) (deps x rho masks)) (cdr t)))]))
  (let loop ([masks (make-list (length eqs) '())])
    (let ([next (map (lambda (d)
                       (let* ([xs (cadr d)] [rho (map list xs (iota (length xs)))])
                         (list-sort < (deps (caddr d) rho masks)))) eqs)])
      (if (equal? next masks) next (loop next)))))
