;; The source counts every positive number, however long the list gets.
(begin
  (define (positives xs)
    (if (null? xs) 0
        (+ (if (< 0 (car xs)) 1 0) (positives (cdr xs)))))
  (define (enough xs)
    (>= (positives xs) 3)))
