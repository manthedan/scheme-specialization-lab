;; Two positions receive the same signed shock but different feedback.
;; Sum the first position's squared final value over every sign history.
(begin
  (define (walk xs a b)
    (if (null? xs) (* a a)
        (let* ((x (car xs)) (d (- a b))
               (u (+ a (* d d))) (v (+ b (* x d))))
          (+ (walk (cdr xs) (+ u x) (+ v x))
             (walk (cdr xs) (- u x) (- v x))))))
  (define (energy xs) (walk xs 1 0)))
