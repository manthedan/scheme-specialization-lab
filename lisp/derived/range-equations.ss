;; Recover the set of observations made by each source scan. The back
;; end has no access to source identifiers or to the benchmark.
(define (win-field facts k) (cadr (assq k facts)))
(define (win-fixed defs)
  (derive-require (equal? (derive-signature defs) '(1)) "expected one list cursor")
  (let* ([d (car defs)] [xs (caadr d)])
    (let loop ([body (caddr d)] [tail xs] [terms '()])
      (if (derive-form? body 'if 3)
          (begin
            (derive-require (and (< (length terms) 32) (equal? (cadr body) (list 'null? tail))
                                 (equal? (caddr body) tail)) "expected guarded lookahead")
            (loop (cadddr body) (list 'cdr tail) (cons (list 'car tail) terms)))
          (begin
            (derive-require (and (>= (length terms) 2) (derive-form? body 'cons 2)
                                 (equal? (caddr body) (list (car d) (list 'cdr xs)))
                                 (pair? (cadr body)) (memq (caadr body) '(min max)))
                            "expected a complete window")
            (let* ([op (caadr body)]
                   [expected (fold-left (lambda (a b) (list op b a)) (car terms) (cdr terms))])
              (derive-require (equal? expected (cadr body)) "omitted or unequal projection")
              (list 'range (length terms) (list op 'z 'arg))))))))

;; Relate a variable-length reduction to the binary operation it applies
;; to an item and the rest. The inductive case reads exactly n-1 items.
(define (win-prefix defs d)
  (define eqn
    (derive-unfold defs d '(#(xs) n)
      (lambda (f args)
        (derive-require (and (eq? f d) (equal? args '(#(tail) (- n 1)))) "not a shrinking fold")
        'arg) derive-project))
  (derive-require (derive-form? eqn 'if 3) "no initial reduction")
  (let ([step (rel-replace (cadddr eqn) 'item 'z)])
    (cond [(and (equal? (cadr eqn) '(= n 0)) (equal? (caddr eqn) 0)
                (member step '((+ z arg) (+ arg z)))) '+]
          [else
           (derive-require (and (equal? (cadr eqn) '(= n 1)) (eq? (caddr eqn) 'item)
                                (eq? (rel-type step) 'key)
                                (exists (lambda (op)
                                          (for-all (lambda (v)
                                                     (let ([x (car v)] [y (cadr v)])
                                                       (= (rel-run step x y) (perform op (list x y)))))
                                                   rel-triples))
                                        '(min max)))
                           "not an extremal reduction")
           step])))

(define (win-range defs)
  ;; A public two-argument entry admits an arbitrary integer width.
  ;; A unary entry computes a width from a separate length recurrence.
  (define sig (derive-signature defs))
  (define binary? (equal? sig '(1 2 2)))
  (define sum? (equal? sig '(1 2 2 1)))
  (derive-require (or binary? sum? (equal? sig '(1 1 2 2 1))) "expected a length-bounded fold")
  (let* ([functions (if binary? defs (cdr defs))]
         [worker (if sum? functions (cdr functions))]
         [inner (car worker)] [outer (cadr worker)] [xs (caadr outer)] [n (cadadr outer)]
         [op (win-prefix defs inner)] [window (list (car inner) xs n)]
         [rest (list (car outer) (list 'cdr xs) n)] [body (caddr outer)])
    (unless binary?
      (let* ([half (car defs)] [v (caadr half)] [entry (caddr worker)] [input (caadr entry)]
             [width (list (car half) input)])
        (derive-require
          (and (equal? (caddr half) `(if (if (null? ,v) #t (null? (cdr ,v))) 0
                                         (+ 1 (,(car half) (cdr (cdr ,v))))))
               (equal? (caddr entry)
                       (list (car outer) input (if sum? width (list '+ 1 width)))))
          "unrecognized length relation")))
    (if sum?
        (begin
          (derive-require (and (eq? op '+) (derive-form? body 'if 3)
                               (pair? (cadddr body)) (memq (car (cadddr body)) '(min max))
                               (equal? body `(if (= (length ,xs) ,n) ,window
                                                 (,(car (cadddr body)) ,window ,rest))))
                          "expected reduction of adjacent sums")
          (list 'rolling (car (cadddr body))))
        (let* ([end (car functions)] [v (caadr end)] [short `(< (length ,xs) ,n)]
               [guard (if binary? `(if (< ,n 1) #t ,short) short)])
          (derive-require
            (and (pair? op) (equal? (caddr end) `(if (null? ,v) ,v (,(car end) (cdr ,v))))
                 (equal? body `(if ,guard (,(car end) ,xs) (cons ,window ,rest))))
            "expected one output per complete window")
          (list 'range (if binary? 'parameter 'half-plus-one) op)))))

(define (counted-equation defs)
  ;; The width is supplied at run time. Count legal starts once at
  ;; entry, then use a decreasing counter instead of calling length.
  (derive-require (equal? (derive-signature defs) '(1 2 3 2)) "expected a counted traversal")
  (let* ([end (car defs)] [v (caadr end)] [inner (cadr defs)] [scan (caddr defs)]
         [entry (cadddr defs)] [x (caadr scan)] [k (cadadr scan)] [n (caddr (cadr scan))]
         [xs (caadr entry)] [w (cadadr entry)] [op (win-prefix defs inner)])
    (derive-require
      (and (equal? (caddr end) `(if (null? ,v) ,v (,(car end) (cdr ,v))))
           (equal? (caddr scan)
                   `(if (= ,n 0) (,(car end) ,x)
                        (cons (,(car inner) ,x ,k) (,(car scan) (cdr ,x) ,k (- ,n 1)))))
           (equal? (caddr entry)
                   `(if (if (< ,w 1) #t (< (length ,xs) ,w)) (,(car end) ,xs)
                        (,(car scan) ,xs ,w (+ 1 (- (length ,xs) ,w))))))
      "unproved count of complete windows")
    (list 'range 'parameter op)))

(define (win-counted defs)
  (let ([spec (counted-equation defs)])
    (derive-require (pair? (caddr spec)) "expected a selector")
    spec))
