;; Empty slice allowed.
(begin
  (define (starting xs)
    (if (null? xs) 0 (max 0 (+ (car xs) (starting (cdr xs))))))
  (define (largest xs)
    (if (null? xs) 0 (max (starting xs) (largest (cdr xs))))))
