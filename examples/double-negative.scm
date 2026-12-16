(define (neighbours xs)
  (if (null? xs) #f
      (if (neighbours (cdr xs)) #t
          (if (< (car xs) 0)
              (if (null? (cdr xs)) #f (< (cadr xs) 0))
              #f))))
