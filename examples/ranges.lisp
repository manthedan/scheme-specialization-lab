;; Neither "impossible" request should reach the residual program.
(let ((d (random 6)))
  (if (< (* d 2) 11)
      (if (< d 3)
          (if (< (+ d 1) 4) (+ d 10) (input "impossible"))
          (if (< d 3) (input "impossible") (+ d 20)))
      (clock)))
