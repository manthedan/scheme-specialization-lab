(import (chezscheme))
(load "lisp/core.ss")
(load "lisp/machine.ss")
(define final (advance (restore "out/sudoku.img")))
(assert (eq? 'done (car final)))
;; The native file is self-contained and receives the original clues.
(load "out/sudoku-solver.ss")
(define puzzle
  (map (lambda (c) (- (char->integer c) (char->integer #\0)))
       (string->list "100007090030020008009600500005300900010080002600004000300000010040000007007000300")))
(assert (equal? (cadr final) (solve puzzle)))
(assert (= (car (analyze puzzle)) 1))
(printf "Resumed the hard puzzle after 100,000 CEK steps in a fresh process. Standalone solver agrees.~%")
