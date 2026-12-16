((duplicate-key unique linear 48
  (begin
    (define (seen xs k) (if (null? xs) #f (or (= (car xs) k) (seen (cdr xs) k))))
    (define (duplicate xs) (and (pair? xs) (or (seen (cdr xs) (car xs)) (duplicate (cdr xs)))))))
 (double-exists unique linear 48
  (begin
    (define (has xs k) (if (null? xs) #f (if (= k (car xs)) #t (has (cdr xs) k))))
    (define (twice xs) (if (null? xs) #f
                           (or (has (cdr xs) (* 2 (car xs))) (has (cdr xs) (* (car xs) 1/2)) (twice (cdr xs)))))))
 (gap-three unique linear 48
  (begin
    (define (found xs k) (if (null? xs) #f (or (= k (car xs)) (found (cdr xs) k))))
    (define (any xs)
      (if (null? xs) #f
          (or (found (cdr xs) (+ (car xs) 3)) (found (cdr xs) (- (car xs) 3)) (any (cdr xs)))))))
 (square-partner unique linear 48
  (begin
    (define (exists-root xs k)
      (if (null? xs) #f (or (= (* (car xs) (car xs)) k) (exists-root (cdr xs) k))))
    (define (hit xs) (and (pair? xs) (or (exists-root (cdr xs) (car xs)) (hit (cdr xs)))))))
 (equal-pair-count numbers linear 48
  (begin
    (define (copies xs k) (if (null? xs) 0 (+ (copies (cdr xs) k) (if (= (car xs) k) 1 0))))
    (define (pairs xs) (if (null? xs) 0 (+ (pairs (cdr xs)) (copies (cdr xs) (car xs)))))))
 (zero-sum-pairs numbers linear 48
  (begin
    (define (copies xs k) (if (null? xs) 0 (+ (if (= k (car xs)) 1 0) (copies (cdr xs) k))))
    (define (cancel xs) (if (null? xs) 0 (+ (copies (cdr xs) (- 0 (car xs))) (cancel (cdr xs)))))))
 (distinct-count numbers linear 48
  (begin
    (define (copies xs k) (if (null? xs) 0 (+ (if (= k (car xs)) 1 0) (copies (cdr xs) k))))
    (define (distinct xs)
      (if (null? xs) 0 (+ (if (= 0 (copies (cdr xs) (car xs))) 1 0) (distinct (cdr xs)))))))
 (max-frequency numbers linear 48
  (begin
    (define (copies xs k) (if (null? xs) 0 (+ (if (= k (car xs)) 1 0) (copies (cdr xs) k))))
    (define (freq xs) (if (null? xs) 0 (max (+ 1 (copies (cdr xs) (car xs))) (freq (cdr xs)))))))
 (harmonious-pairs numbers linear 48
  (begin
    (define (copies xs k) (if (null? xs) 0 (+ (if (= k (car xs)) 1 0) (copies (cdr xs) k))))
    (define (pairs xs)
      (if (null? xs) 0
          (+ (pairs (cdr xs)) (+ (copies (cdr xs) (- (car xs) 1)) (copies (cdr xs) (+ (car xs) 1))))))))
 (disjoint-sum-pairs numbers linear 48
  ;; Greedily remove a matched complement before the next search.
  (begin
    (define (count xs k) (if (null? xs) 0 (+ (if (= k (car xs)) 1 0) (count (cdr xs) k))))
    (define (drop xs k)
      (if (null? xs) xs (if (= (car xs) k) (cdr xs) (cons (car xs) (drop (cdr xs) k)))))
    (define (solve xs)
      (if (null? xs) 0 (let ((k (- 3 (car xs))))
                         (if (< 0 (count (cdr xs) k)) (+ 1 (solve (drop (cdr xs) k))) (solve (cdr xs)))))))))
