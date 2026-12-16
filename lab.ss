(import (chezscheme))

(define (read-one path) (call-with-input-file path read))
(define mix-source (read-one "mix.scm"))

;; On ordinary execution, staging annotations are identities.
(define-syntax later
  (syntax-rules () [(_ op arg ...) (op arg ...)]))
(define (lift value) value)

(define (two-input body)
  `(lambda (s x)
     (let loop ([x x])
       (let walk ([s s]) ,body))))

(define (one-input body)
  `(lambda (x) (let loop ([x x]) ,body)))

(define (run body) (eval (one-input body)))
(define mix (eval (two-input mix-source)))

(define interpreter (read-one "interpreter.scm"))
(define interpret (eval (two-input interpreter)))

;; Capture names at expansion time and their values at run time.
(define-syntax freeze
  (syntax-rules ()
    [(_ (name ...) (lambda (arg) body))
     (list 'body '(arg . input) (cons 'name name) ...)]))

(define (affine a b)
  (freeze (a b) (lambda (t) (+ (* a t) b))))

(define (compose f g)
  (freeze (f g) (lambda (z) (f (g z)))))
