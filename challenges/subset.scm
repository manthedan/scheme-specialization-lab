(begin
  (define (possible xs remaining)
    (if (null? xs) (= remaining 0)
        (if (possible (cdr xs) remaining) #t
            (possible (cdr xs) (- remaining (car xs))))))
  (define (subset xs) (possible xs 13)))
