;; Start on step zero and pay for every visited step. Jumps have size 1 or 2.
(define (cheapest fees)
  (if (null? fees) 0
      (+ (car fees)
         (min (cheapest (cdr fees))
              (if (null? (cdr fees)) 0 (cheapest (cddr fees)))))))
