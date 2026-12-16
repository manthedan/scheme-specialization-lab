(load "loom.ss")

;; Count actual binary + applications in the generated Chez programs.
;; Compile once. Validation, iteration and expt aren't counted as additions.
(define (with-counter source)
  (let* ([n 0]
         [plus (lambda (a b) (set! n (+ n 1)) (+ a b))]
         [f ((eval `(lambda (+) ,source)) plus)])
    (lambda (xs ys)
      (set! n 0)
      (let ([answer (f xs ys)]) (list answer n)))))

(define K '(* (- x y) (- x y)))
(define terms (polynomial-terms K))
(define fast (with-counter (pair-source K 'factored)))
(define slow (with-counter (pair-source K 'nested)))
(define integrated (run (mix mix-source sum-interpreter)))
(assert (equal? (integrated terms) (mix sum-interpreter terms)))
(printf "Terms (coefficient, x degree, y degree)   ~s~%" terms)
(pretty-print (mix sum-interpreter terms))
(display "Length of each list     Nested additions     Factored additions\n")
(for-each
  (lambda (n)
    (let* ([xs (iota n)] [ys (reverse xs)]
           [ref (slow xs ys)] [out (fast xs ys)])
      (assert (= (car ref) (car out)))
      (assert (= (cadr ref) (* n n)))
      (assert (= (cadr out) (+ 3 (* 6 n))))
      (printf "~19d~21d~23d~%" n (cadr ref) (cadr out))))
  '(8 32 128 512 2048))

;; Fit no coefficients from examples. Test distinct static programs and
;; data with duplicates, empty inputs, unequal lengths and exact fractions.
(define bags '(() (0) (-2 0 1 1) (1/2 2/3 -1/5) (3 5) (123456789012345678901234 1)))
(define comparisons 0)
(for-each
  (lambda (k)
    (let ([a (eval (pair-source k 'nested))] [b (compile-pair-sum k)]
          [q (compile-pair-query k)] [empty (pair-summary k)])
      (assert (equal? (integrated (polynomial-terms k))
                      (mix sum-interpreter (polynomial-terms k))))
      (for-each
        (lambda (xs)
          (for-each
            (lambda (ys)
              (let* ([s (fold-left (lambda (s v) (pair-insert s 'x v)) empty xs)]
                     [t (fold-left (lambda (s v) (pair-insert s 'y v)) s ys)])
                (assert (= (a xs ys) (b xs ys) (q t))))
              (set! comparisons (+ comparisons 1)))
            bags))
        bags)))
  (list K 0 7 'x 'y '(* x y) '(- y x) '(- (* x y) (* y x))
        '(+ (* 1/3 (* x x)) (* y (* y y))) '(* (+ x y) (* (+ x y) (+ x y)))))
(define (fails? thunk) (guard (c [(error? c) #t]) (thunk) #f))
(assert (fails? (lambda () (compile-pair-sum '(random 6)))))
(assert (fails? (lambda () (compile-pair-sum '(* 1.5 x)))))
(assert (fails? (lambda () ((compile-pair-sum K) '(1.0) '(1)))))
(printf "~a exact comparisons and domain checks passed.~%" comparisons)

;; Fork a saved stream. The history can be discarded. Compile the query
;; again from a plain S-expression in a separate process.
(define initial (pair-summary K))
(define s (pair-insert (pair-insert (pair-insert initial 'x 1) 'y 4) 'x 3))
(define q (compile-pair-query K))
(assert (= (q s) 10))
(assert (= (q (pair-insert s 'y 2)) 12))
(assert (= (q (pair-insert s 'y 5)) 30))
(assert (= (q s) 10))
(assert (fails? (lambda () (q (pair-summary '(* x y))))))
(call-with-output-file "out/pairs.scm"
  (lambda (out) (write (list K s) out) (newline out)) 'replace)
