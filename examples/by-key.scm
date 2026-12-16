(define (subtotal rows target)
  (if (null? rows) 0
      (+ (if (= target (car (car rows))) (cdr (car rows)) 0)
         (subtotal (cdr rows) target))))
