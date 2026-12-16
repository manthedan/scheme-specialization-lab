(let ((average (mean xs)))
  (mean (map (lambda (v) (square (- v average))) xs)))
