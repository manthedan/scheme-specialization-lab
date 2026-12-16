((dice-parity bits linear 11
  ;; Count ways to label each bit as ignored, kept or complemented, summing to 5.
  (begin
    (define (ways xs k)
      (if (null? xs) (if (= k 0) 1 0)
          (+ (ways (cdr xs) k)
             (+ (ways (cdr xs) (- k (car xs))) (ways (cdr xs) (- k (- 1 (car xs))))))))
    (define (count xs) (ways xs 5))))
 (prime-gap-pairs numbers linear 48
  ;; Count forward differences in the set of one-digit primes.
  (begin
    (define (freq xs k) (if (null? xs) 0 (+ (if (= k (car xs)) 1 0) (freq (cdr xs) k))))
    (define (count xs)
      (if (null? xs) 0
          (let ((x (car xs)) (t (cdr xs)))
            (+ (count t) (+ (+ (freq t (+ x 2)) (freq t (+ x 3)))
                             (+ (freq t (+ x 5)) (freq t (+ x 7))))))))))
 (longest-step-chain positive linear 12
  ;; Longest subsequence starting at 1 with successive difference exactly one.
  (begin
    (define (grow xs want)
      (if (null? xs) 0
          (if (= (car xs) want)
              (max (grow (cdr xs) want) (+ 1 (grow (cdr xs) (+ (car xs) 1))))
              (grow (cdr xs) want))))
    (define (best xs) (grow xs 1))))
 (exact-segments signed linear 48
  ;; Total length of all segments summing to 2.
  (begin
    (define (extend xs k d)
      (if (null? xs) 0
          (+ (if (= k (car xs)) d 0) (extend (cdr xs) (- k (car xs)) (+ d 1)))))
    (define (total xs) (if (null? xs) 0 (+ (extend xs 2 1) (total (cdr xs)))))))
 (affine-subarrays numbers linear 48
  ;; Count nonempty subarrays with average 3.
  (begin
    (define (go xs k)
      (if (null? xs) 0 (let ((next (+ k (- (car xs) 3))))
                        (+ (if (= next 0) 1 0) (go (cdr xs) next)))))
    (define (all xs) (if (null? xs) 0 (+ (go xs 0) (all (cdr xs)))))))
 (alignment-count grid square 6
  ;; Count paths with skips on either side and a diagonal on symbol matches.
  (define (ways a b)
    (if (or (null? a) (null? b)) 1
        (+ (+ (ways (cdr a) b) (ways a (cdr b)))
           (if (= (car a) (car b)) (ways (cdr a) (cdr b)) 0)))))
 (least-crossing grid square 7
  ;; Each visited interior cell costs the absolute difference of its labels.
  (define (path a b)
    (if (or (null? a) (null? b)) 0
        (let ((d (- (car a) (car b))))
          (+ (max d (- 0 d)) (min (path a (cdr b)) (path (cdr a) b)))))))
 (match-multiplicity grid square 6
  (define (pairs a b)
    (if (or (null? a) (null? b)) 0
        (+ (if (= (car a) (car b)) 1 0)
           (- (+ (pairs (cdr a) b) (pairs a (cdr b))) (pairs (cdr a) (cdr b)))))))
 (reward-below records n-log-n 48
  (define (reward xs cap)
    (if (null? xs) 0 (+ (if (< (car (car xs)) cap) (cdr (car xs)) 0) (reward (cdr xs) cap)))))
 (per-key-streak records linear 48
  (define (streak xs k)
    (if (null? xs) 0
        (let ((old (streak (cdr xs) k)))
          (if (= (car (car xs)) k) (if (< 0 (cdr (car xs))) (+ 1 old) 0) old))))))
