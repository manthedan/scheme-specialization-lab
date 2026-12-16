(begin
  (define (choose xs n)
    (if (null? xs)
        (* n n)
        (+ (choose (cdr xs) n)
           (choose (cdr xs) (+ (* n 10) (car xs))))))
  (define (subsequence-squares xs) (choose xs 0)))
