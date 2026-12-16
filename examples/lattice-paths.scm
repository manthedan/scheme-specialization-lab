(define (paths a b)
  (if (null? a) 1
      (if (null? b) 1
          (+ (paths a (cdr b)) (paths (cdr a) b)))))
