;; Interactive offline compiler. No teacher or example loader.
(load "experiments.ss")
(load "teaching/compiler.ss")
(define learned (read-one "teaching/first/library.scm"))
(define (compile-learned src) (discover-with-lessons src learned))
