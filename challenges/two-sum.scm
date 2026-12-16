(begin
  (define (contains xs target)
    (if (null? xs) #f
        (if (= (car xs) target) #t (contains (cdr xs) target))))
  (define (two-sum xs)
    (if (null? xs) #f
        (if (contains (cdr xs) (- 9 (car xs))) #t (two-sum (cdr xs))))))
