;; This runs in a fresh Chez process with no definitions from lab.ss.
(import (chezscheme))
(load "out/program.so")
(load "out/compiler.scm")
(load "out/generator.scm")

(define saved (call-with-input-file "out/closure.scm" read))
(define source (call-with-input-file "interpreter.scm" read))
(define (instantiate body) (eval `(lambda (x) (let loop ([x x]) ,body))))

(define rebuilt (instantiate (generate-compiler source)))
(assert (equal? (rebuilt saved) (compile-closure saved)))
(define recompiled (instantiate (rebuilt saved)))
(for-each
  (lambda (x)
    (assert (= (compiled x) (recompiled x) (+ (* 6 x) 16))))
  '(-20 0 1/2 4 100000000000000000000))
(printf "Fresh process at 4 -> ~s (native), ~s (regenerated)\n"
        (compiled 4) (recompiled 4))
