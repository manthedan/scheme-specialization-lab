;; Internal nodes are pairs. Leaves are numbers. Distances count edges.
(begin
  (define (height t)
    (if (pair? t) (+ 1 (max (height (car t)) (height (cdr t)))) 0))
  (define (diameter t)
    (if (pair? t)
        (max (diameter (car t))
             (diameter (cdr t))
             (+ 2 (+ (height (car t)) (height (cdr t)))))
        0)))
