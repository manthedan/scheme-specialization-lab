(load "experiments.ss")
(load "lisp/constraints/sudoku.ss")
(define diagonal? (member "--diagonal" (command-line-arguments)))
(define input (or (getenv "PUZZLE") (if diagonal? sudoku-x-example sudoku-example)))
(define board
  (guard (ex [else
              (fprintf (current-error-port) "Invalid puzzle. Use 81 digits with 0 or . for blanks.~%")
              (exit 1)])
    (sudoku-board input)))
(define result
  (if diagonal? ((cover-native (force sudoku-x-plan)) board 2 #t)
      (sudoku-analyze board)))
(printf "~a~%" (case (car result)
                 [(0) "No solution."]
                 [(1) "Unique solution."]
                 [else "Multiple solutions. Showing one."]))
(when (cadr result) (sudoku-print (cadr result)))
(printf "~s placements tried, ~s branching nodes. Search stops after two solutions.~%"
        (caddr result) (cadddr result))
