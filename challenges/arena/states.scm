((stock-cooldown prices linear 13
  (begin
    (define (gain xs holding)
      (if (null? xs) 0
          (if holding
              (max (gain (cdr xs) #t) (+ (car xs) (if (null? (cdr xs)) 0 (gain (cddr xs) #f))))
              (max (gain (cdr xs) #f) (- (gain (cdr xs) #t) (car xs))))))
    (define (trade xs) (gain xs #f))))
 (two-transactions prices linear 18
  (begin
    (define (gain xs holding n)
      (if (or (null? xs) (= n 0)) 0
          (if holding (max (gain (cdr xs) #t n) (+ (car xs) (gain (cdr xs) #f (- n 1))))
              (max (gain (cdr xs) #f n) (- (gain (cdr xs) #t n) (car xs))))))
    (define (trade xs) (gain xs #f 2))))
 (alternating-sum positive linear 11
  (begin
    (define (score xs plus)
      (if (null? xs) 0
          (max (score (cdr xs) plus)
               (+ (if plus (car xs) (- 0 (car xs))) (score (cdr xs) (not plus))))))
    (define (best xs) (score xs #t))))
 (one-free-stair prices linear 12
  (begin
    (define (cost xs coupon)
      (if (null? xs) 0
          (let ((pay (+ (car xs) (min (cost (cdr xs) coupon)
                                       (if (null? (cdr xs)) 0 (cost (cddr xs) coupon))))))
            (if coupon (min pay (cost (cdr xs) #f)
                                 (if (null? (cdr xs)) 0 (cost (cddr xs) #f))) pay))))
    (define (solve xs) (cost xs #t))))
 (monotone-flips bits linear 48
  (begin
    (define (flip xs ones)
      (if (null? xs) 0
          (let ((up (+ (- 1 (car xs)) (flip (cdr xs) #t))))
            (if ones up (min up (+ (car xs) (flip (cdr xs) #f)))))))
    (define (cost xs) (flip xs #f))))
 (ordered-triples bits linear 24
  ;; Count subsequences 0,1,0.
  (begin
    (define (match xs i)
      (cond ((= i 3) 1) ((null? xs) 0)
            (else (+ (match (cdr xs) i)
                     (if (= (car xs) (if (= i 1) 1 0)) (match (cdr xs) (+ i 1)) 0)))))
    (define (count xs) (match xs 0))))
 (paint-houses prices linear 10
  ;; Three colors cost x, 2, or |x-4|. Neighbors must differ.
  (begin
    (define (paint xs last)
      (if (null? xs) 0
          (let ((x (car xs)))
            (min (if (= last 1) 1000000 (+ x (paint (cdr xs) 1)))
                 (if (= last 2) 1000000 (+ 2 (paint (cdr xs) 2)))
                 (if (= last 3) 1000000 (+ (max (- x 4) (- 4 x)) (paint (cdr xs) 3)))))))
    (define (cost xs) (paint xs 0))))
 (single-deletion numbers linear 36
  ;; Largest contiguous sum with at most one deletion. Empty slice allowed.
  (begin
    (define (start-here xs spare)
      (if (null? xs) 0
          (max 0 (+ (car xs) (start-here (cdr xs) spare)) (if spare (start-here (cdr xs) #f) 0))))
    (define (best xs) (if (null? xs) 0 (max (start-here xs #t) (best (cdr xs)))))))
 (odd-selection bits linear 11
  (begin
    (define (ways xs odd)
      (if (null? xs) (if odd 1 0)
          (+ (ways (cdr xs) odd) (ways (cdr xs) (if (= (car xs) 1) (not odd) odd)))))
    (define (count xs) (ways xs #f))))
 (choose-four numbers linear 16
  (begin
    (define (pick xs k)
      (cond ((= k 0) 0) ((null? xs) -1000000)
            (else (max (pick (cdr xs) k) (+ (car xs) (pick (cdr xs) (- k 1)))))))
    (define (best xs) (if (or (null? xs) (null? (cdr xs)) (null? (cddr xs)) (null? (cdr (cddr xs))))
                          0 (pick xs 4))))))
