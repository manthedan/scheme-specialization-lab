;; Try every starting position and count the positive run there.
(begin
  (define (prefix xs)
    (if (null? xs) 0
        (if (< 0 (car xs)) (+ 1 (prefix (cdr xs))) 0)))
  (define (longest xs)
    (if (null? xs) 0
        (max (prefix xs) (longest (cdr xs))))))
