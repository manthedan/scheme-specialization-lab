;; Challenges that may need a different representation or schedule.
((three-sum numbers square 24
  (begin
    (define (hit xs k) (and (pair? xs) (or (= (car xs) k) (hit (cdr xs) k))))
    (define (pair xs k)
      (and (pair? xs) (or (hit (cdr xs) (- k (car xs))) (pair (cdr xs) k))))
    (define (triple xs)
      (and (pair? xs) (or (pair (cdr xs) (- 0 (car xs))) (triple (cdr xs)))))))
 (histogram positive linear 48
  (begin
    (define (extend xs h w)
      (if (null? xs) 0
          (let ((m (min h (car xs))))
            (max (* m (+ w 1)) (extend (cdr xs) m (+ w 1))))))
    (define (area xs) (if (null? xs) 0 (max (extend xs 1000000 0) (area (cdr xs)))))))
 (zero-sum-slices signed linear 48
  (begin
    (define (starts xs acc)
      (if (null? xs) 0 (let ((s (+ acc (car xs)))) (+ (if (= s 0) 1 0) (starts (cdr xs) s)))))
    (define (count xs) (if (null? xs) 0 (+ (starts xs 0) (count (cdr xs)))))))
 (daily-warmer descending linear 48
  (begin
    (define (wait xs k d)
      (cond ((null? xs) 0) ((< k (car xs)) d) (else (wait (cdr xs) k (+ 1 d)))))
    (define (days xs) (if (null? xs) xs (cons (wait (cdr xs) (car xs) 1) (days (cdr xs)))))))
 (container-water positive linear 48
  (begin
    (define (right xs h w)
      (if (null? xs) 0 (max (* w (min h (car xs))) (right (cdr xs) h (+ 1 w)))))
    (define (largest xs) (if (null? xs) 0 (max (right (cdr xs) (car xs) 1) (largest (cdr xs)))))))
 (majority-vote numbers linear 48
  ;; All inputs to this exercise use integers above -1000.
  (begin
    (define (freq xs k) (if (null? xs) 0 (+ (freq (cdr xs) k) (if (= (car xs) k) 1 0))))
    (define (scan xs all)
      (cond ((null? xs) -1000) ((> (* 2 (freq all (car xs))) (length all)) (car xs))
            (else (scan (cdr xs) all))))
    (define (majority xs) (scan xs xs))))
 (longest-palindrome digits square 24
  (begin
    (define (at xs i) (if (zero? i) (car xs) (at (cdr xs) (- i 1))))
    (define (pal xs n) (or (< n 2) (and (= (car xs) (at xs (- n 1))) (pal (cdr xs) (- n 2)))))
    (define (prefix xs n) (if (pal xs n) n (prefix xs (- n 1))))
    (define (best xs) (if (null? xs) 0 (max (prefix xs (length xs)) (best (cdr xs)))))))
 (trapped-rain prices linear 48
  (begin
    (define (right xs) (if (null? xs) 0 (max (car xs) (right (cdr xs)))))
    (define (water xs left)
      (if (null? xs) 0
          (+ (max 0 (- (min left (right xs)) (car xs))) (water (cdr xs) (max left (car xs))))))
    (define (trap xs) (water xs 0))))
 (longest-distinct digits linear 48
  (begin
    (define (seen xs k) (and (pair? xs) (or (= k (car xs)) (seen (cdr xs) k))))
    (define (extend xs used)
      (if (or (null? xs) (seen used (car xs))) 0 (+ 1 (extend (cdr xs) (cons (car xs) used)))))
    (define (end xs) (if (null? xs) xs (end (cdr xs))))
    (define (best xs) (if (null? xs) 0 (max (extend xs (end xs)) (best (cdr xs)))))))
 (sliding-max numbers linear 64
  ;; Fixed width three, output one maximum per complete window.
  (define (windows xs)
    (cond ((null? xs) xs) ((null? (cdr xs)) (cdr xs)) ((null? (cddr xs)) (cddr xs))
          (else (cons (max (car xs) (cadr xs) (car (cddr xs))) (windows (cdr xs))))))))
