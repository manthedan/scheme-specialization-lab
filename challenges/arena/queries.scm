;; Each binary source answers ONE request. The workload repeats it n times.
((latest-reading records linear 64
  (define (latest rows k)
    (cond ((null? rows) -1) ((= k (car (car rows))) (cdr (car rows))) (else (latest (cdr rows) k)))))
 (per-key-high records linear 64
  (define (high rows k)
    (if (null? rows) 0 (let ((v (high (cdr rows) k)))
                          (if (= k (car (car rows))) (max (cdr (car rows)) v) v)))))
 (ledger-reset records linear 64
  (define (balance rows k)
    (if (null? rows) 0
        (let ((x (cdr (car rows))) (prev (balance (cdr rows) k)))
          (if (= (car (car rows)) k) (if (negative? x) 0 (+ prev x)) prev)))))
 (parity-by-key keys linear 64
  (define (odd-count xs k)
    (if (null? xs) 0 (let ((old (odd-count (cdr xs) k)))
                        (if (= (car xs) k) (- 1 old) old)))))
 (power-bucket keys linear 64
  (define (energy xs k)
    (if (null? xs) 0 (+ (if (= (* (car xs) (car xs)) k) (car xs) 0) (energy (cdr xs) k)))))
 (mismatch-penalty records linear 64
  (define (loss rows k)
    (if (null? rows) 0
        (+ (if (= k (car (car rows))) -1 (max 0 (cdr (car rows)))) (loss (cdr rows) k)))))
 (first-position keys linear 64
  ;; First occurrence counted from the front, or the length if absent.
  (define (before xs k)
    (if (null? xs) 0 (if (= (car xs) k) 0 (+ 1 (before (cdr xs) k))))))
 (weighted-votes records linear 64
  (define (margin rows k)
    (if (null? rows) 0
        (let ((x (cdr (car rows))))
          (+ (if (= k (car (car rows))) x (- 0 x)) (margin (cdr rows) k))))))
 (rank-requests keys n-log-n 64
  (define (rank xs k)
    (if (null? xs) 0 (+ (if (< (car xs) k) 1 0) (rank (cdr xs) k)))))
 (nearest-distance keys n-log-n 64
  (define (distance xs k)
    (if (null? xs) 1000000
        (min (max (- (car xs) k) (- k (car xs))) (distance (cdr xs) k))))))
