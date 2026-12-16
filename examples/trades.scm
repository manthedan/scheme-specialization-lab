;; Maximize cash by buying and selling at most one item at a time.
;; Prices are nonnegative. Holding unsold stock at the end earns nothing.
(begin
  (define (profit prices holding)
    (if (null? prices) 0
        (let ((price (car prices)) (later (cdr prices)))
          (if holding
              (max (profit later #t) (+ (profit later #f) price))
              (max (profit later #f) (- (profit later #t) price))))))
  (define (trade prices) (profit prices #f)))
