((equal-sum-splits
   numbers
   linear
   48
   (begin
     (define (sum xs)
       (if (null? xs) 0 (+ (car xs) (sum (cdr xs)))))
     (define (split xs left)
       (if (or (null? xs) (null? (cdr xs)))
           0
           (let ([next (+ left (car xs))])
             (+ (if (= next (sum (cdr xs))) 1 0)
                (split (cdr xs) next)))))
     (define (count xs) (split xs 0))))
  (second-greater
    descending
    n-log-n
    64
    (begin
      (define (seek xs k n)
        (if (null? xs)
            -1
            (if (< k (car xs))
                (if (= n 1) (car xs) (seek (cdr xs) k (- n 1)))
                (seek (cdr xs) k n))))
      (define (seconds xs)
        (if (null? xs)
            xs
            (cons (seek (cdr xs) (car xs) 2) (seconds (cdr xs)))))))
  (odd-subarray-sum
    numbers
    linear
    48
    (begin
      (define (starts xs odd acc)
        (if (null? xs)
            0
            (let ([s (+ acc (car xs))])
              (+ (if odd s 0) (starts (cdr xs) (not odd) s)))))
      (define (total xs)
        (if (null? xs) 0 (+ (starts xs #t 0) (total (cdr xs))))))))
