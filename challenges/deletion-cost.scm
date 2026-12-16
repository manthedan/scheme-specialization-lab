;; Each positive element is its own deletion cost.
(define (cost a b)
  (cond ((null? a) (if (null? b) 0 (+ (car b) (cost a (cdr b)))))
        ((null? b) (+ (car a) (cost (cdr a) b)))
        ((= (car a) (car b)) (cost (cdr a) (cdr b)))
        (else (min (+ (car a) (cost (cdr a) b))
                   (+ (car b) (cost a (cdr b)))))))
