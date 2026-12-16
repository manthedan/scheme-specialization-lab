((increasing-subsequence positive n-log-n 12
  (begin
    (define (pick xs lower)
      (if (null? xs) 0
          (let ((x (car xs)) (skip (pick (cdr xs) lower)))
            (if (< lower x) (max skip (+ 1 (pick (cdr xs) x))) skip))))
    (define (longest xs) (pick xs 0))))
 (decreasing-weight descending n-log-n 12
  (begin
    (define (down xs upper)
      (if (null? xs) 0
          (max (down (cdr xs) upper)
               (if (< (car xs) upper) (+ (car xs) (down (cdr xs) (car xs))) 0))))
    (define (best xs) (down xs 1000000))))
 (increasing-count positive n-log-n 12
  ;; Count every nonempty strictly increasing subsequence.
  (begin
    (define (ways xs floor)
      (if (null? xs) 0
          (+ (ways (cdr xs) floor) (if (< floor (car xs)) (+ 1 (ways (cdr xs) (car xs))) 0))))
    (define (total xs) (ways xs 0))))
 (reverse-pairs numbers n-log-n 48
  (begin
    (define (small xs k)
      (if (null? xs) 0 (+ (if (< (* 2 (car xs)) k) 1 0) (small (cdr xs) k))))
    (define (total xs) (if (null? xs) 0 (+ (small (cdr xs) (car xs)) (total (cdr xs)))))))
 (positive-pair-sum numbers n-log-n 48
  (begin
    (define (above xs k) (if (null? xs) 0 (+ (above (cdr xs) k) (if (< k (car xs)) 1 0))))
    (define (total xs) (if (null? xs) 0 (+ (above (cdr xs) (- 0 (car xs))) (total (cdr xs)))))))
 (discounted-pairs numbers n-log-n 48
  ;; Sum the cheaper later prices for every strictly dearer item.
  (begin
    (define (below xs k) (if (null? xs) 0 (+ (if (< (car xs) k) (car xs) 0) (below (cdr xs) k))))
    (define (total xs) (if (null? xs) 0 (+ (below (cdr xs) (car xs)) (total (cdr xs)))))))
 (range-pairs numbers n-log-n 48
  ;; Integer elements. Count later values within two, inclusive.
  (begin
    (define (rank xs k) (if (null? xs) 0 (+ (rank (cdr xs) k) (if (< (car xs) k) 1 0))))
    (define (pairs xs)
      (if (null? xs) 0
          (+ (pairs (cdr xs)) (- (rank (cdr xs) (+ (car xs) 3)) (rank (cdr xs) (- (car xs) 2))))))))
 (min-removals positive n-log-n 11
  ;; Keep a nondecreasing sequence.
  (begin
    (define (remove-count xs last)
      (if (null? xs) 0
          (let ((drop (+ 1 (remove-count (cdr xs) last))))
            (if (< (car xs) last) drop (min drop (remove-count (cdr xs) (car xs)))))))
    (define (solve xs) (remove-count xs 0))))
 (next-greater-sum descending linear 48
  (begin
    (define (next xs v) (if (null? xs) 0 (if (< v (car xs)) (car xs) (next (cdr xs) v))))
    (define (sum xs) (if (null? xs) 0 (+ (next (cdr xs) (car xs)) (sum (cdr xs)))))))
 (right-smaller-max numbers n-log-n 48
  ;; Largest number of smaller elements to the right of any element.
  (begin
    (define (smaller xs k) (if (null? xs) 0 (+ (if (< (car xs) k) 1 0) (smaller (cdr xs) k))))
    (define (peak xs) (if (null? xs) 0 (max (smaller (cdr xs) (car xs)) (peak (cdr xs))))))))
