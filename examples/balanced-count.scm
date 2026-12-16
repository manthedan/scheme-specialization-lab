;; Equal numbers of positive and nonpositive items, in any order.
(begin
  (define (net xs)
    (if (null? xs) 0
        (+ (if (< 0 (car xs)) 1 -1) (net (cdr xs)))))
  (define (balanced xs) (= (net xs) 0)))
