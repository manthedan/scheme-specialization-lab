;; The gain k adjusts by the prediction error. Both the position and
;; prediction evolve on every branch. No mode flag is supplied.
(begin
  (define (walk xs a b k)
    (if (null? xs) (* a a)
        (let* ((x (car xs)) (d (- a (* k b))) (gain (+ k d))
               (bias (* d (- d x))) (up (+ b x)) (down (- b x)))
          (+ (walk (cdr xs) (+ (* gain up) bias) up gain)
             (walk (cdr xs) (+ (* gain down) bias) down gain)))))
  (define (energy xs) (walk xs 1 0 1)))
