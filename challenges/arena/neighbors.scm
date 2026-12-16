;; Ten first-match searches. The final three deliberately need more
;; than a comparison of the current and candidate values.
((shop-discounts positive linear 64
  ;; Each price is reduced by the first later price no greater than it.
  (begin
    (define (discount xs k) (if (null? xs) 0 (if (<= (car xs) k) (car xs) (discount (cdr xs) k))))
    (define (total-off xs) (if (null? xs) 0 (+ (discount (cdr xs) (car xs)) (total-off (cdr xs)))))))
 (next-drop positive linear 64
  (begin
    (define (loss xs k) (if (null? xs) 0 (if (< (car xs) k) (- k (car xs)) (loss (cdr xs) k))))
    (define (drawdowns xs) (if (null? xs) xs (cons (loss (cdr xs) (car xs)) (drawdowns (cdr xs)))))))
 (peak-wait descending linear 64
  (begin
    (define (next xs k d)
      (if (null? xs) 0 (if (>= (car xs) k) d (next (cdr xs) k (+ d 1)))))
    (define (worst xs) (if (null? xs) 0 (max (next (cdr xs) (car xs) 1) (worst (cdr xs)))))))
 (level-changes bits linear 64
  (begin
    (define (change xs k d)
      (if (null? xs) 0 (if (not (= k (car xs))) d (change (cdr xs) k (+ 1 d)))))
    (define (delay xs) (if (null? xs) xs (cons (change (cdr xs) (car xs) 1) (delay (cdr xs)))))))
 (barrier-area positive linear 64
  ;; Largest area ending immediately before a strictly shorter bar.
  (begin
    (define (until xs h d)
      (if (null? xs) 0 (if (< (car xs) h) (* h d) (until (cdr xs) h (+ d 1)))))
    (define (best xs) (if (null? xs) 0 (max (until (cdr xs) (car xs) 1) (best (cdr xs)))))))
 (recovery-cost descending linear 64
  (begin
    (define (gain xs k d)
      (if (null? xs) 0 (if (< k (car xs)) (* d (- (car xs) k)) (gain (cdr xs) k (+ d 1)))))
    (define (sum xs) (if (null? xs) 0 (+ (gain (cdr xs) (car xs) 1) (sum (cdr xs)))))))
 (next-ceiling descending linear 64
  (begin
    (define (ceiling xs k)
      (if (null? xs) -1 (if (or (= (car xs) k) (< k (car xs))) (car xs) (ceiling (cdr xs) k))))
    (define (levels xs) (if (null? xs) xs (cons (ceiling (cdr xs) (car xs)) (levels (cdr xs)))))))
 (repeat-distance unique linear 64
  (begin
    (define (wait xs k d)
      (if (null? xs) 0 (if (= (car xs) k) d (wait (cdr xs) k (+ d 1)))))
    (define (gaps xs) (if (null? xs) xs (cons (wait (cdr xs) (car xs) 1) (gaps (cdr xs)))))))
 (threshold-jump descending n-log-n 64
  (begin
    (define (next xs k)
      (if (null? xs) 0 (if (< (+ k 5) (car xs)) (car xs) (next (cdr xs) k))))
    (define (jumps xs) (if (null? xs) xs (cons (next (cdr xs) (car xs)) (jumps (cdr xs)))))))
 (second-greater descending n-log-n 64
  (begin
    (define (seek xs k n)
      (if (null? xs) -1
          (if (< k (car xs)) (if (= n 1) (car xs) (seek (cdr xs) k (- n 1))) (seek (cdr xs) k n))))
    (define (seconds xs) (if (null? xs) xs (cons (seek (cdr xs) (car xs) 2) (seconds (cdr xs))))))))
