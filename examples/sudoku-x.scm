;; Diagonal Sudoku adds two more constraints to the pairwise rule.
(define (sudoku-x board)
  (colour-search 81 9
    (lambda (i j)
      (let ((r (quotient i 9)) (c (modulo i 9))
            (s (quotient j 9)) (d (modulo j 9)))
        (or (= r s) (= c d)
            (and (= (quotient r 3) (quotient s 3))
                 (= (quotient c 3) (quotient d 3)))
            (and (= r c) (= s d))
            (and (= (+ r c) 8) (= (+ s d) 8)))))
    board))
