;; Pick any subset of a list of weights, with no two neighbours.
(define (best xs)
  (if (null? xs)
      0
      (max (best (cdr xs))
           (+ (car xs)
              (if (null? (cdr xs)) 0 (best (cddr xs)))))))
