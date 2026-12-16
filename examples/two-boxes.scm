(begin
  (define (assign-two xs a b)
    (if (null? xs)
        (and (positive? a) (positive? b))
        (let ((x (car xs)) (tail (cdr xs)))
          (or (assign-two tail (+ a x) b)
              (assign-two tail a (+ b x))))))
  (define (both-filled? xs) (assign-two xs 0 0)))
