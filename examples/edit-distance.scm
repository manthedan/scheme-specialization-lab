(define (distance xs ys)
  (cond ((null? xs) (length ys))
        ((null? ys) (length xs))
        ((= (car xs) (car ys))
         (distance (cdr xs) (cdr ys)))
        (else
         (+ 1 (min (distance (cdr xs) ys)
                   (distance xs (cdr ys))
                   (distance (cdr xs) (cdr ys)))))))
