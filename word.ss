;; Optional backend, independent of mix. Interpret the arithmetic fragment
;; over Z/(2^64) so the C operations have defined overflow behavior.
(import (chezscheme))
(load "out/compiler.scm")

(define (to-c e)
  (cond
    [(eq? e 'x) "x"]
    [(and (pair? e) (eq? (car e) 'quote) (integer? (cadr e)) (exact? (cadr e)))
     (format "UINT64_C(~a)" (modulo (cadr e) (expt 2 64)))]
    [(and (pair? e) (memq (car e) '(+ - *)))
     (format "(~a ~a ~a)" (to-c (cadr e)) (car e) (to-c (caddr e)))]
    [else (error 'to-c "expected integer arithmetic" e)]))

(define body (compile-closure (call-with-input-file "out/closure.scm" read)))
(display "#include <stdint.h>\n")
(printf "uint64_t saved(uint64_t x) { return ~a; }\n" (to-c body))
