;; Load lisp/constraints/colour.scm for the unspecialized solver.
(define (sudoku board)
  (colour-search 81 9
    (lambda (i j)
      (let ((r (quotient i 9)) (c (modulo i 9))
            (s (quotient j 9)) (d (modulo j 9)))
        (or (= r s) (= c d)
            (and (= (quotient r 3) (quotient s 3))
                 (= (quotient c 3) (quotient d 3))))))
    board))
