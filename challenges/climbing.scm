(define (ways steps)
  (if (null? steps) 1
      (+ (ways (cdr steps))
         (if (null? (cdr steps)) 0 (ways (cddr steps))))))
