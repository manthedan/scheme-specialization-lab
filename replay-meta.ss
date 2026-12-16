(import (chezscheme))
(load "lisp/core.ss")
(load "lisp/machine.ss")
(define expected (call-with-input-file "out/meta-answer.scm" read))
(define end (advance (restore "out/meta.img")))
(assert (equal? end (list 'done expected)))
(printf "Fresh process resumed the switched analyzer and recovered all ~d reachable states.~%"
        (bitwise-bit-count expected))
