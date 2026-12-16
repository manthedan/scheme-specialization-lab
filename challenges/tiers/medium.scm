((product-except-self scans numbers linear 48
  "Return every product with one position omitted, without division."
  (begin
    (define (product xs) (if (null? xs) 1 (* (car xs) (product (cdr xs)))))
    (define (omit xs left)
      (if (null? xs) xs (cons (* left (product (cdr xs))) (omit (cdr xs) (* left (car xs))))))
    (define (products xs) (omit xs 1))))
 (fair-cuts scans numbers linear 48
  "Count cuts into two nonempty pieces where every left value is at most every right value."
  (begin
    (define (low xs) (if (null? (cdr xs)) (car xs) (min (car xs) (low (cdr xs)))))
    (define (scan xs top)
      (if (null? xs) 0 (+ (if (<= top (low xs)) 1 0) (scan (cdr xs) (max top (car xs))))))
    (define (count xs) (if (null? xs) 0 (scan (cdr xs) (car xs))))))
 (negative-stretches segments signed linear 48
  "Count contiguous slices with strictly negative product."
  (begin
    (define (run xs neg)
      (if (or (null? xs) (zero? (car xs))) 0
          (let ((next (if (negative? (car xs)) (not neg) neg)))
            (+ (if next 1 0) (run (cdr xs) next)))))
    (define (count xs) (if (null? xs) 0 (+ (run xs #f) (count (cdr xs)))))))
 (longest-balanced-bits segments alternating linear 48
  "Find the longest slice with equal counts of zeros and ones."
  (begin
    (define (grow xs d n)
      (if (null? xs) 0 (let ((next (+ d (if (= (car xs) 1) 1 -1))))
                         (max (if (= next 0) n 0) (grow (cdr xs) next (+ n 1))))))
    (define (longest xs) (if (null? xs) 0 (max (grow xs 0 1) (longest (cdr xs)))))))
 (even-square-mass segments numbers linear 48
  "Sum the squares of the sums of all nonempty even-length slices."
  (begin
    (define (extend xs even acc)
      (if (null? xs) 0 (let ((s (+ acc (car xs))))
                         (+ (if even (* s s) 0) (extend (cdr xs) (not even) s)))))
    (define (mass xs) (if (null? xs) 0 (+ (extend xs #f 0) (mass (cdr xs)))))))
 (closest-repeat hashing unique linear 48
  "Find the smallest index gap between equal values, or zero if none."
  (begin
    (define (seek xs k n) (cond ((null? xs) 1000000) ((= k (car xs)) n)
                                (else (seek (cdr xs) k (+ n 1)))))
    (define (best xs) (if (null? xs) 1000000 (min (seek (cdr xs) (car xs) 1) (best (cdr xs)))))
    (define (gap xs) (let ((x (best xs))) (if (= x 1000000) 0 x)))))
 (prefix-repairs choices numbers n-log-n 12
  "Remove as few entries as possible so every remaining prefix sum is nonnegative."
  (begin
    (define (drop xs balance)
      (if (null? xs) 0
          (let ((next (+ balance (car xs))) (skip (+ 1 (drop (cdr xs) balance))))
            (if (negative? next) skip (min skip (drop (cdr xs) next))))))
    (define (cost xs) (drop xs 0))))
 (twice-caught neighbors positive n-log-n 64
  "For each value give the second later strictly smaller value, or -1."
  (begin
    (define (find xs k remaining)
      (if (null? xs) -1
          (if (< (car xs) k) (if (= remaining 1) (car xs) (find (cdr xs) k (- remaining 1)))
              (find (cdr xs) k remaining))))
    (define (hits xs) (if (null? xs) xs (cons (find (cdr xs) (car xs) 2) (hits (cdr xs)))))))
 (collision-times neighbors positive linear 64
  "For each item return the distance to the first later value no larger, or zero."
  (begin
    (define (delay xs k d)
      (if (null? xs) 0 (if (<= (car xs) k) d (delay (cdr xs) k (+ d 1)))))
    (define (times xs) (if (null? xs) xs (cons (delay (cdr xs) (car xs) 1) (times (cdr xs)))))))
 (overtake-bill order numbers n-log-n 48
  "Sum the positive excess x[j] - x[i] over all i < j."
  (begin
    (define (bill xs k)
      (if (null? xs) 0 (+ (if (< k (car xs)) (- (car xs) k) 0) (bill (cdr xs) k))))
    (define (total xs) (if (null? xs) 0 (+ (bill (cdr xs) (car xs)) (total (cdr xs)))))))
 (hiring-threshold queries records n-log-n 64
  "For each minimum rating, sum positive bonuses from records at or above that rating."
  (define (payout rows floor)
    (if (null? rows) 0
        (+ (if (>= (car (car rows)) floor) (max 0 (cdr (car rows))) 0) (payout (cdr rows) floor)))))
 (matching-runs queries records linear 64
  "For each key count contiguous runs of rows with that key."
  (define (runs rows k)
    (if (null? rows) 0
        (+ (if (and (= k (car (car rows)))
                    (or (null? (cdr rows)) (not (= k (car (cadr rows)))))) 1 0)
           (runs (cdr rows) k)))))
 (no-three choices positive linear 13
  "Maximize selected value without taking three consecutive entries."
  (begin
    (define (pick xs streak)
      (if (null? xs) 0
          (let ((skip (pick (cdr xs) 0)))
            (if (= streak 2) skip (max skip (+ (car xs) (pick (cdr xs) (+ 1 streak))))))))
    (define (best xs) (pick xs 0))))
 (stair-waiver choices prices linear 12
  "Pay each visited tile. Once at most, jump three instead of walking one. Land exactly at the end."
  (begin
    (define (step xs jump)
      (if (null? xs) 0
          (+ (car xs) (let ((walk (step (cdr xs) jump)))
                        (if (and jump (pair? (cdr xs)) (pair? (cddr xs)))
                            (min walk (step (cdr (cddr xs)) #f)) walk)))))
    (define (cost xs) (step xs #t))))
 (alternating-colors choices alternating linear 12
  "Count nonempty alternating subsequences of a bit string by position."
  (begin
    (define (ways xs prev)
      (if (null? xs) 0
          (+ (ways (cdr xs) prev) (if (= (car xs) prev) 0 (+ 1 (ways (cdr xs) (car xs)))))))
    (define (total xs) (ways xs -1))))
 (pair-or-pay choices prices linear 15
  "Partition into singles costing face value or adjacent pairs costing their absolute difference. Minimize cost."
  (define (pay xs)
    (cond ((null? xs) 0) ((null? (cdr xs)) (car xs))
          (else (let ((d (- (car xs) (cadr xs))))
                  (min (+ (car xs) (pay (cdr xs))) (+ (max d (- 0 d)) (pay (cddr xs)))))))))
 (asymmetric-edit grids grid square 6
  "Minimize conversion cost with insertion 2, deletion 1 and replacement equal to absolute symbol distance."
  (define (edit a b)
    (cond ((null? a) (* 2 (length b))) ((null? b) (length a))
          (else (let ((d (- (car a) (car b))))
                  (min (+ 1 (edit (cdr a) b)) (+ 2 (edit a (cdr b)))
                       (+ (max d (- 0 d)) (edit (cdr a) (cdr b)))))))))
 (bounded-weaves grids grid square 8
  "Count interleavings by origin. A head may go next if the other queue is empty or its head is at most one smaller."
  (define (ways a b)
    (if (or (null? a) (null? b)) 1
        (+ (if (<= (car a) (+ 1 (car b))) (ways (cdr a) b) 0)
           (if (<= (car b) (+ 1 (car a))) (ways a (cdr b)) 0)))))
 (subtree-variance trees tree linear 48
  "Sum squared differences over all unordered pairs of leaves."
  (begin
    (define (size t) (if (number? t) 1 (+ (size (car t)) (size (cdr t)))))
    (define (sum t) (if (number? t) t (+ (sum (car t)) (sum (cdr t)))))
    (define (sq t) (if (number? t) (* t t) (+ (sq (car t)) (sq (cdr t)))))
    (define (pairs t)
      (if (number? t) 0
          (let ((a (car t)) (b (cdr t)))
            (+ (+ (pairs a) (pairs b))
               (- (+ (* (size a) (sq b)) (* (size b) (sq a))) (* 2 (* (sum a) (sum b))))))))))
 (flip-to-sort trees tree linear 48
  "Can swapping children at any forks put the leaves in nondecreasing order?"
  (begin
    (define (lo t) (if (number? t) t (min (lo (car t)) (lo (cdr t)))))
    (define (hi t) (if (number? t) t (max (hi (car t)) (hi (cdr t)))))
    (define (sortable t)
      (if (number? t) #t
          (let ((a (car t)) (b (cdr t)))
            (and (or (<= (hi a) (lo b)) (<= (hi b) (lo a))) (sortable a) (sortable b))))))))
