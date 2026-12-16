((single-trade positive linear 64
  (begin
    (define (highest xs) (if (null? xs) 0 (max (car xs) (highest (cdr xs)))))
    (define (earn xs) (if (null? xs) 0 (max (- (highest xs) (car xs)) (earn (cdr xs)))))))
 (increasing-run positive linear 64
  (begin
    (define (up xs)
      (if (null? xs) 0 (if (and (pair? (cdr xs)) (< (car xs) (cadr xs))) (+ 1 (up (cdr xs))) 1)))
    (define (longest xs) (if (null? xs) 0 (max (up xs) (longest (cdr xs)))))))
 (constant-slices bits linear 64
  (begin
    (define (same xs)
      (if (and (pair? (cdr xs)) (= (car xs) (cadr xs))) (+ 1 (same (cdr xs))) 1))
    (define (tally xs) (if (null? xs) 0 (+ (same xs) (tally (cdr xs)))))))
 (arithmetic-slices positive linear 48
  (begin
    (define (run xs)
      (cond ((or (null? xs) (null? (cdr xs)) (null? (cddr xs))) 0)
            ((= (+ (car xs) (car (cddr xs))) (* 2 (cadr xs))) (+ 1 (run (cdr xs)))) (else 0)))
    (define (total xs) (if (null? xs) 0 (+ (run xs) (total (cdr xs)))))))
 (peak-suffix-mass numbers linear 64
  (begin
    (define (mass xs) (if (null? xs) 0 (+ (car xs) (mass (cdr xs)))))
    (define (best xs) (if (null? xs) 0 (max (mass xs) (best (cdr xs)))))))
 (visible-buildings descending linear 64
  (begin
    (define (h xs) (if (null? xs) 0 (max (car xs) (h (cdr xs)))))
    (define (visible xs) (if (null? xs) 0 (+ (if (> (car xs) (h (cdr xs))) 1 0) (visible (cdr xs)))))))
 (suffix-products numbers linear 64
  (begin
    (define (product xs) (if (null? xs) 1 (* (car xs) (product (cdr xs)))))
    (define (sum xs) (if (null? xs) 0 (+ (product xs) (sum (cdr xs)))))))
 (max-absolute-slice numbers linear 48
  (begin
    (define (high xs) (if (null? xs) 0 (max 0 (+ (car xs) (high (cdr xs))))))
    (define (low xs) (if (null? xs) 0 (min 0 (+ (car xs) (low (cdr xs))))))
    (define (best xs) (if (null? xs) 0 (max (high xs) (- 0 (low xs)) (best (cdr xs)))))))
 (binary-inversions bits linear 64
  (begin
    (define (zeros xs) (if (null? xs) 0 (+ (if (zero? (car xs)) 1 0) (zeros (cdr xs)))))
    (define (swaps xs) (if (null? xs) 0 (+ (if (= 1 (car xs)) (zeros (cdr xs)) 0) (swaps (cdr xs)))))))
 (best-sightseeing positive linear 64
  (begin
    (define (discount xs)
      (if (null? (cdr xs)) (car xs) (max (car xs) (- (discount (cdr xs)) 1))))
    (define (pair-score xs)
      (if (or (null? xs) (null? (cdr xs))) 0
          (max (- (+ (car xs) (discount (cdr xs))) 1) (pair-score (cdr xs))))))))
