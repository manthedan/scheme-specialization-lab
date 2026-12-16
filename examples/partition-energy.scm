(begin
  (define (split xs left right)
    (if (null? xs)
        (let ((gap (- left right))) (* gap gap))
        (let ((x (car xs)) (rest (cdr xs)))
          (+ (split rest (+ left x) right)
             (split rest left (+ right x))))))
  (define (partition-energy xs) (split xs 0 0)))
