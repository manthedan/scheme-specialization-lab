(load "lab.ss")

(define generator (mix mix-source mix-source))
(define cogen (run generator))
(assert (equal? (cogen mix-source) generator))

;; Generate compilers by both routes, then compare source, not only outputs.
(define (compiler-for source)
  (let ([compiler (cogen source)])
    (assert (equal? compiler (mix mix-source source)))
    (run compiler)))

(define compile-closure (compiler-for interpreter))
(define (check-closure saved expected)
  (let* ([body (compile-closure saved)]
         [compiled (run body)])
    (assert (equal? body (mix interpreter saved)))
    (for-each
      (lambda (x)
        (assert (= (interpret saved x) (compiled x) (expected x))))
      '(-12 -1/2 0 1/3 1 4 7 100000000000000000000))))

(check-closure (freeze () (lambda (x) x)) values)
(check-closure (freeze () (lambda (x) 17)) (lambda (x) 17))
(check-closure (freeze () (lambda (x) (if (< x 0) (- 0 x) x))) abs)
(check-closure (compose (affine 3 1) (affine 2 5)) (lambda (x) (+ (* 6 x) 16)))
(assert (equal? (compile-closure (compose (affine 3 1) (affine 2 5)))
                '(+ (* '3 (+ (* '2 x) '5)) '1)))

;; Nested lexical scope, argument duplication, and noncommuting functions.
(define square (freeze () (lambda (v) (* v v))))
(define shift (affine 1 10))
(check-closure (compose square shift) (lambda (x) (* (+ x 10) (+ x 10))))
(check-closure (compose shift square) (lambda (x) (+ 10 (* x x))))
(check-closure (compose square (compose shift square))
               (lambda (x) (expt (+ (* x x) 10) 2)))
(define shadow
  (let ([a 7] [f (affine 3 2)])
    (freeze (a f) (lambda (t) (+ (f (+ t a)) a)))))
(check-closure shadow (lambda (t) (+ (* 3 (+ t 7)) 2 7)))

;; A second language. A list of symbols describes the allowed alphabet.
;; walk unrolls membership tests, loop keeps consuming the unknown stream.
(define alphabet
  '(cond
     [(null? s) (later null? x)]
     [else (later if (later null? x) (lift '#t)
             (later if (later eq? (later car x) (lift (car s)))
                       (loop (later cdr x))
                       (walk (cdr s))))]))
(define accept? (eval (two-input alphabet)))
(define compile-alphabet (compiler-for alphabet))
(for-each
  (lambda (letters)
    (let* ([body (compile-alphabet letters)] [recognize (run body)])
      (assert (equal? body (mix alphabet letters)))
      (for-each
        (lambda (stream)
          (let ([expected (for-all (lambda (c) (and (memq c letters) #t)) stream)])
            (assert (eq? expected (accept? letters stream)))
            (assert (eq? expected (recognize stream)))))
        '(() (a) (b a) (b b a b a) (a c) (z)))))
  '(() (a) (b a) (a b c)))
(display "All projection, closure and alphabet checks passed.\n")
