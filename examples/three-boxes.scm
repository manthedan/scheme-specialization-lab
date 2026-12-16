(begin
  (define (assign-three xs a b c)
    (if (null? xs)
        (and (positive? a) (positive? b) (positive? c))
        (let ((x (car xs)) (tail (cdr xs)))
          (or (assign-three tail (+ x a) b c)
              (assign-three tail a (+ x b) c)
              (assign-three tail a b (+ x c))))))
  (define (three-filled? xs) (assign-three xs 0 0 0)))
