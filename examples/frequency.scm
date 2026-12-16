(define (frequency xs x)
  (if (null? xs) 0
      (+ (if (= (car xs) x) 1 0) (frequency (cdr xs) x))))
