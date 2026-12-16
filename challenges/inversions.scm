(begin
  (define (smaller xs item)
    (if (null? xs) 0 (+ (if (< (car xs) item) 1 0) (smaller (cdr xs) item))))
  (define (inversions xs)
    (if (null? xs) 0
        (+ (smaller (cdr xs) (car xs)) (inversions (cdr xs))))))
