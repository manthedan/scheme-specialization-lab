((common-block
   grid
   square
   7
   (begin
     (define (prefix a b)
       (if (and (pair? a) (pair? b) (= (car a) (car b)))
           (+ 1 (prefix (cdr a) (cdr b)))
           0))
     (define (longest a b)
       (if (or (null? a) (null? b))
           0
           (max (prefix a b)
                (longest a (cdr b))
                (longest (cdr a) b))))))
 (mirror-symmetry
   tree
   linear
   64
   (begin
     (define (mirror a b)
       (if (number? a)
           (and (number? b) (= a b))
           (and (pair? b)
                (mirror (car a) (cdr b))
                (mirror (cdr a) (car b)))))
     (define (symmetric t) (mirror t t))))
 (nearest-distance
   keys
   n-log-n
   64
   (define (distance xs k)
     (if (null? xs)
         1000000
         (min (max (- (car xs) k) (- k (car xs)))
              (distance (cdr xs) k)))))
 (disjoint-sum-pairs
   numbers
   linear
   48
   (begin
     (define (count xs k)
       (if (null? xs)
           0
           (+ (if (= k (car xs)) 1 0) (count (cdr xs) k))))
     (define (drop xs k)
       (if (null? xs)
           xs
           (if (= (car xs) k)
               (cdr xs)
               (cons (car xs) (drop (cdr xs) k)))))
     (define (solve xs)
       (if (null? xs)
           0
           (let ([k (- 3 (car xs))])
             (if (< 0 (count (cdr xs) k))
                 (+ 1 (solve (drop (cdr xs) k)))
                 (solve (cdr xs))))))))
 (min-removals
   positive
   n-log-n
   11
   (begin
     (define (remove-count xs last)
       (if (null? xs)
           0
           (let ([drop (+ 1 (remove-count (cdr xs) last))])
             (if (< (car xs) last)
                 drop
                 (min drop (remove-count (cdr xs) (car xs)))))))
     (define (solve xs) (remove-count xs 0))))
 (target-cardinality
   small
   linear
   10
   (begin
     (define (ways xs n k)
       (if (null? xs)
           (if (and (= n 0) (= k 0)) 1 0)
           (+ (ways (cdr xs) n k)
              (ways (cdr xs) (- n (car xs)) (- k 1)))))
     (define (count xs) (ways xs 3 3))))
 (histogram
   positive
   linear
   48
   (begin
     (define (extend xs h w)
       (if (null? xs)
           0
           (let ([m (min h (car xs))])
             (max (* m (+ w 1)) (extend (cdr xs) m (+ w 1))))))
     (define (area xs)
       (if (null? xs)
           0
           (max (extend xs 1000000 0) (area (cdr xs)))))))
 (container-water
   positive
   linear
   48
   (begin
     (define (right xs h w)
       (if (null? xs)
           0
           (max (* w (min h (car xs))) (right (cdr xs) h (+ 1 w)))))
     (define (largest xs)
       (if (null? xs)
           0
           (max (right (cdr xs) (car xs) 1) (largest (cdr xs)))))))
 (majority-vote
   numbers
   linear
   48
   (begin
     (define (freq xs k)
       (if (null? xs)
           0
           (+ (freq (cdr xs) k) (if (= (car xs) k) 1 0))))
     (define (scan xs all)
       (cond
         [(null? xs) -1000]
         [(> (* 2 (freq all (car xs))) (length all)) (car xs)]
         [else (scan (cdr xs) all)]))
     (define (majority xs) (scan xs xs))))
 (longest-palindrome
   digits
   square
   24
   (begin
     (define (at xs i)
       (if (zero? i) (car xs) (at (cdr xs) (- i 1))))
     (define (pal xs n)
       (or (< n 2)
           (and (= (car xs) (at xs (- n 1))) (pal (cdr xs) (- n 2)))))
     (define (prefix xs n) (if (pal xs n) n (prefix xs (- n 1))))
     (define (best xs)
       (if (null? xs)
           0
           (max (prefix xs (length xs)) (best (cdr xs)))))))
 (trapped-rain
   prices
   linear
   48
   (begin
     (define (right xs)
       (if (null? xs) 0 (max (car xs) (right (cdr xs)))))
     (define (water xs left)
       (if (null? xs)
           0
           (+ (max 0 (- (min left (right xs)) (car xs)))
              (water (cdr xs) (max left (car xs))))))
     (define (trap xs) (water xs 0))))
 (longest-distinct
   digits
   linear
   48
   (begin
     (define (seen xs k)
       (and (pair? xs) (or (= k (car xs)) (seen (cdr xs) k))))
     (define (extend xs used)
       (if (or (null? xs) (seen used (car xs)))
           0
           (+ 1 (extend (cdr xs) (cons (car xs) used)))))
     (define (end xs) (if (null? xs) xs (end (cdr xs))))
     (define (best xs)
       (if (null? xs)
           0
           (max (extend xs (end xs)) (best (cdr xs)))))))
 (sliding-max
   numbers
   linear
   64
   (define (windows xs)
     (cond
       [(null? xs) xs]
       [(null? (cdr xs)) (cdr xs)]
       [(null? (cddr xs)) (cddr xs)]
       [else
        (cons
          (max (car xs) (cadr xs) (car (cddr xs)))
          (windows (cdr xs)))])))
 (repeat-distance
   unique
   linear
   64
   (begin
     (define (wait xs k d)
       (if (null? xs)
           0
           (if (= (car xs) k) d (wait (cdr xs) k (+ d 1)))))
     (define (gaps xs)
       (if (null? xs)
           xs
           (cons (wait (cdr xs) (car xs) 1) (gaps (cdr xs)))))))
 (threshold-jump
   descending
   n-log-n
   64
   (begin
     (define (next xs k)
       (if (null? xs)
           0
           (if (< (+ k 5) (car xs)) (car xs) (next (cdr xs) k))))
     (define (jumps xs)
       (if (null? xs)
           xs
           (cons (next (cdr xs) (car xs)) (jumps (cdr xs)))))))
 (exact-segments
   signed
   linear
   48
   (begin
     (define (extend xs k d)
       (if (null? xs)
           0
           (+ (if (= k (car xs)) d 0)
              (extend (cdr xs) (- k (car xs)) (+ d 1)))))
     (define (total xs)
       (if (null? xs) 0 (+ (extend xs 2 1) (total (cdr xs)))))))
 (reward-below
   records
   n-log-n
   48
   (define (reward xs cap)
     (if (null? xs)
         0
         (+ (if (< (car (car xs)) cap) (cdr (car xs)) 0)
            (reward (cdr xs) cap)))))
 (four-sum
   numbers
   square
   14
   (begin
     (define (has xs k n)
       (cond
         [(= n 0) (= 0 k)]
         [(null? xs) #f]
         [else
          (or (has (cdr xs) k n)
              (has (cdr xs) (- k (car xs)) (- n 1)))]))
     (define (solve xs) (has xs 0 4))))
 (shortest-cover
   positive
   linear
   48
   (begin
     (define (size xs remaining)
       (cond
         [(<= remaining 0) 0]
         [(null? xs) 1000000]
         [else (+ 1 (size (cdr xs) (- remaining (car xs))))]))
     (define (best xs)
       (if (null? xs)
           1000000
           (min (size xs 100) (best (cdr xs)))))))
 (stock-span
   positive
   linear
   48
   (begin
     (define (span xs k)
       (if (and (pair? xs) (<= (car xs) k))
           (+ 1 (span (cdr xs) k))
           0))
     (define (spans xs)
       (if (null? xs)
           xs
           (cons (+ 1 (span (cdr xs) (car xs))) (spans (cdr xs)))))))
 (longest-zigzag
   tree
   linear
   48
   (begin
     (define (zig t left)
       (if (number? t)
           0
           (+ 1 (if left (zig (car t) #f) (zig (cdr t) #t)))))
     (define (best t)
       (if (number? t)
           0
           (max (zig t #t)
                (zig t #f)
                (best (car t))
                (best (cdr t)))))))
 (max-window-sum
   numbers
   linear
   48
   (begin
     (define (half xs)
       (if (or (null? xs) (null? (cdr xs)))
           0
           (+ 1 (half (cddr xs)))))
     (define (first xs n)
       (if (= n 0) 0 (+ (car xs) (first (cdr xs) (- n 1)))))
     (define (scan xs n)
       (if (= (length xs) n)
           (first xs n)
           (max (first xs n) (scan (cdr xs) n))))
     (define (largest xs) (scan xs (half xs)))))
 (suffix-leaders
   numbers
   linear
   48
   (begin
     (define (hi xs)
       (if (null? (cdr xs)) (car xs) (max (car xs) (hi (cdr xs)))))
     (define (keep xs)
       (if (null? xs)
           xs
           (if (= (hi xs) (car xs))
               (cons (car xs) (keep (cdr xs)))
               (keep (cdr xs)))))))
 (increasing-triplet
   positive
   linear
   18
   (begin
     (define (can xs lower left)
       (cond
         [(= left 0) #t]
         [(null? xs) #f]
         [else
          (or (can (cdr xs) lower left)
              (and (< lower (car xs))
                   (can (cdr xs) (car xs) (- left 1))))]))
     (define (triplet xs) (can xs 0 3)))))
