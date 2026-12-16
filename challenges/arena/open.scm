;; Familiar tasks outside the most common successful representations.
((four-sum numbers square 14
  (begin
    (define (has xs k n)
      (cond ((= n 0) (= 0 k)) ((null? xs) #f)
            (else (or (has (cdr xs) k n) (has (cdr xs) (- k (car xs)) (- n 1))))))
    (define (solve xs) (has xs 0 4))))
 (shortest-cover positive linear 48
  ;; Shortest contiguous run reaching 100. Return a sentinel on failure.
  (begin
    (define (size xs remaining)
      (cond ((<= remaining 0) 0) ((null? xs) 1000000)
            (else (+ 1 (size (cdr xs) (- remaining (car xs)))))))
    (define (best xs) (if (null? xs) 1000000 (min (size xs 100) (best (cdr xs)))))))
 (stock-span positive linear 48
  ;; The input is newest first. Count consecutive older prices no larger.
  (begin
    (define (span xs k)
      (if (and (pair? xs) (<= (car xs) k)) (+ 1 (span (cdr xs) k)) 0))
    (define (spans xs)
      (if (null? xs) xs (cons (+ 1 (span (cdr xs) (car xs))) (spans (cdr xs)))))))
 (odd-subarray-sum numbers linear 48
  (begin
    (define (starts xs odd acc)
      (if (null? xs) 0 (let ((s (+ acc (car xs))))
                        (+ (if odd s 0) (starts (cdr xs) (not odd) s)))))
    (define (total xs) (if (null? xs) 0 (+ (starts xs #t 0) (total (cdr xs)))))))
 (longest-zigzag tree linear 48
  (begin
    (define (zig t left)
      (if (number? t) 0 (+ 1 (if left (zig (car t) #f) (zig (cdr t) #t)))))
    (define (best t)
      (if (number? t) 0 (max (zig t #t) (zig t #f) (best (car t)) (best (cdr t)))))))
 (sum-leaf-distances tree linear 48
  ;; Sum distances over unordered pairs of leaves, counted at their common ancestor.
  (begin
    (define (count t) (if (number? t) 1 (+ (count (car t)) (count (cdr t)))))
    (define (depth t) (if (number? t) 0 (+ (count t) (+ (depth (car t)) (depth (cdr t))))))
    (define (total t)
      (if (number? t) 0
          (let ((a (car t)) (b (cdr t)))
            (+ (+ (total a) (total b))
               (+ (* (+ (depth a) (count a)) (count b)) (* (+ (depth b) (count b)) (count a)))))))))
 (subtree-means tree linear 48
  ;; Number of branches with equal mean leaf values on the two sides.
  (begin
    (define (size t) (if (number? t) 1 (+ (size (car t)) (size (cdr t)))))
    (define (sum t) (if (number? t) t (+ (sum (car t)) (sum (cdr t)))))
    (define (equal-means t)
      (if (number? t) 0
          (let ((a (car t)) (b (cdr t)))
            (+ (if (= (* (sum a) (size b)) (* (sum b) (size a))) 1 0)
               (+ (equal-means a) (equal-means b))))))))
 (max-window-sum numbers linear 48
  ;; Window size equals half the input length, rounded down.
  (begin
    (define (half xs)
      (if (or (null? xs) (null? (cdr xs))) 0 (+ 1 (half (cddr xs)))))
    (define (first xs n) (if (= n 0) 0 (+ (car xs) (first (cdr xs) (- n 1)))))
    (define (scan xs n)
      (if (= (length xs) n) (first xs n) (max (first xs n) (scan (cdr xs) n))))
    (define (largest xs) (scan xs (half xs)))))
 (suffix-leaders numbers linear 48
  (begin
    (define (hi xs) (if (null? (cdr xs)) (car xs) (max (car xs) (hi (cdr xs)))))
    (define (keep xs) (if (null? xs) xs
                          (if (= (hi xs) (car xs)) (cons (car xs) (keep (cdr xs))) (keep (cdr xs)))))))
 (increasing-triplet positive linear 18
  (begin
    (define (can xs lower left)
      (cond ((= left 0) #t) ((null? xs) #f)
            (else (or (can (cdr xs) lower left)
                      (and (< lower (car xs)) (can (cdr xs) (car xs) (- left 1)))))))
    (define (triplet xs) (can xs 0 3)))))
