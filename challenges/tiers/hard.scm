((merge-piles intervals positive cubic 7
  "Merge adjacent piles until one remains. Minimize the sum of all merged weights."
  (begin
    (define (mass xs n) (if (= n 0) 0 (+ (car xs) (mass (cdr xs) (- n 1)))))
    (define (drop xs n) (if (= n 0) xs (drop (cdr xs) (- n 1))))
    (define (cost xs n cut)
      (cond ((< n 2) 0) ((= cut n) 1000000000)
            (else (min (+ (mass xs n) (+ (cost xs cut 1) (cost (drop xs cut) (- n cut) 1)))
                       (cost xs n (+ cut 1))))))
    (define (merge-all xs) (cost xs (length xs) 1))))
 (burst-chain intervals digits cubic 6
  "Remove one item at a time. Score its value times its two current neighbors, using 1 outside. Maximize total."
  (begin
    (define (at xs i) (if (zero? i) (car xs) (at (cdr xs) (- i 1))))
    (define (drop xs n) (if (= n 0) xs (drop (cdr xs) (- n 1))))
    (define (best xs n left right i)
      (if (= i n) 0
          (let ((x (at xs i)))
            (max (best xs n left right (+ i 1))
                 (+ (* left (* x right))
                    (+ (best xs i left x 0) (best (drop xs (+ i 1)) (- n (+ i 1)) x right 0)))))))
    (define (burst xs) (best xs (length xs) 1 1 0))))
 (palindrome-pieces intervals digits square 11
  "Find the fewest nonempty palindromes whose concatenation is the input."
  (begin
    (define (drop xs n) (if (= n 0) xs (drop (cdr xs) (- n 1))))
    (define (pal xs n)
      (or (< n 2) (and (= (car xs) (car (drop xs (- n 1)))) (pal (cdr xs) (- n 2)))))
    (define (pieces xs n)
      (cond ((null? xs) 0) ((< (length xs) n) 1000000)
            (else (min (if (pal xs n) (+ 1 (pieces (drop xs n) 1)) 1000000)
                       (pieces xs (+ n 1))))))
    (define (best xs) (pieces xs 1))))
 (distinct-words hashing bits linear 18
  "Count distinct subsequences by value, including the empty word."
  (begin
    (define (find xs k) (if (or (null? xs) (= k (car xs))) xs (find (cdr xs) k)))
    (define (words xs)
      (if (null? xs) 1
          (let ((again (find (cdr xs) (car xs))))
            (- (* 2 (words (cdr xs))) (if (null? again) 0 (words (cdr again)))))))))
 (bracket-completions choices brackets square 14
  "Count balanced parentheses assignments. Each zero becomes +1 or -1, other symbols are fixed."
  (begin
    (define (ways xs depth)
      (cond ((negative? depth) 0) ((null? xs) (if (= depth 0) 1 0))
            (else (+ (if (>= (car xs) 0) (ways (cdr xs) (+ depth 1)) 0)
                     (if (<= (car xs) 0) (ways (cdr xs) (- depth 1)) 0)))))
    (define (count xs) (ways xs 0))))
 (limited-exchange choices prices linear 17
  "Maximize profit with at most two trades, fee 1 per sale and a mandatory idle day after selling."
  (begin
    (define (profit xs held remaining)
      (if (or (null? xs) (= remaining 0)) 0
          (if held
              (max (profit (cdr xs) #t remaining)
                   (+ (- (car xs) 1) (if (null? (cdr xs)) 0 (profit (cddr xs) #f (- remaining 1)))))
              (max (profit (cdr xs) #f remaining) (- (profit (cdr xs) #t remaining) (car xs))))))
    (define (trade xs) (profit xs #f 2))))
 (tree-cameras trees tree linear 10
  "Cover all vertices with as few cameras as possible. Each sees itself, its parent and its children."
  (begin
    (define (cost t parent here)
      (cond ((number? t) (if here 1 (if parent 0 1000000)))
            (else
             (let* ((l (car t)) (r (cdr t))
                    (a (cost l here #t)) (b (cost l here #f))
                    (c (cost r here #t)) (d (cost r here #f)))
               (if (or here parent) (+ (if here 1 0) (+ (min a b) (min c d)))
                   (min (+ a (min c d)) (+ b c)))))))
    (define (place t) (min (cost t #f #t) (cost t #f #f)))))
 (fork-matching trees tree linear 10
  "Select disjoint tree edges. Each pays the absolute leaf sum below its child. Maximize total pay."
  (begin
    (define (mass t) (if (number? t) t (+ (mass (car t)) (mass (cdr t)))))
    (define (edge t) (let ((s (mass t))) (max s (- 0 s))))
    (define (best t used)
      (if (number? t) 0
          (let* ((l (car t)) (r (cdr t)) (a (best l #f)) (b (best r #f)))
            (if used (+ a b)
                (max (+ a b) (+ (edge l) (+ (best l #t) b)) (+ (edge r) (+ a (best r #t))))))))
    (define (matching t) (best t #f))))
 (slice-minima segments positive linear 48
  "Sum the minima of all nonempty contiguous slices."
  (begin
    (define (extend xs low)
      (if (null? xs) 0 (let ((m (min low (car xs)))) (+ m (extend (cdr xs) m)))))
    (define (total xs) (if (null? xs) 0 (+ (extend xs (car xs)) (total (cdr xs)))))))
 (shortest-signed segments losses linear 48
  "Find the shortest nonempty slice summing to at least 7 with negative values allowed. Return zero if absent."
  (begin
    (define (reach xs s d)
      (if (null? xs) 1000000 (let ((v (+ s (car xs)))) (if (>= v 7) d (reach (cdr xs) v (+ d 1))))))
    (define (best xs) (if (null? xs) 1000000 (min (reach xs 0 1) (best (cdr xs)))))
    (define (shortest xs) (let ((d (best xs))) (if (= d 1000000) 0 d)))))
 (slice-band order numbers n-log-n 48
  "Count contiguous nonempty slices whose sum lies between -2 and 5 inclusive."
  (begin
    (define (grow xs sum)
      (if (null? xs) 0 (let ((v (+ sum (car xs))))
                         (+ (if (and (<= -2 v) (<= v 5)) 1 0) (grow (cdr xs) v)))))
    (define (total xs) (if (null? xs) 0 (+ (grow xs 0) (total (cdr xs)))))))
 (right-ranks order numbers n-log-n 48
  "Report for each position how many strictly smaller values follow it."
  (begin
    (define (below xs k) (if (null? xs) 0 (+ (if (< (car xs) k) 1 0) (below (cdr xs) k))))
    (define (ranks xs) (if (null? xs) xs (cons (below (cdr xs) (car xs)) (ranks (cdr xs)))))))
 (weighted-chain order positive n-log-n 12
  "Maximize the sum of squared labels of a strictly increasing subsequence."
  (begin
    (define (grow xs prev)
      (if (null? xs) 0
          (let ((x (car xs)) (skip (grow (cdr xs) prev)))
            (if (< prev x) (max skip (+ (* x x) (grow (cdr xs) x))) skip))))
    (define (heaviest xs) (grow xs 0))))
 (increasing-paths graphs dag linear 14
  "For each start vertex count nonempty directed paths in a DAG with increasing vertex labels. Parallel edges are distinct."
  (begin
    (define (walk edges all v)
      (if (null? edges) 0
          (+ (if (= v (car (car edges))) (+ 1 (walk all all (cdr (car edges)))) 0)
             (walk (cdr edges) all v))))
    (define (paths edges v) (walk edges edges v))))
 (transpose-edit grids grid square 6
  "Minimum unit edits with insert, delete, substitute and swap of adjacent symbols. Swaps cannot overlap other edits."
  (define (cost a b)
    (cond ((null? a) (length b)) ((null? b) (length a))
          (else (min (+ 1 (cost (cdr a) b)) (+ 1 (cost a (cdr b)))
                     (+ (if (= (car a) (car b)) 0 1) (cost (cdr a) (cdr b)))
                     (if (and (pair? (cdr a)) (pair? (cdr b)) (= (car a) (cadr b)) (= (cadr a) (car b)))
                         (+ 1 (cost (cddr a) (cddr b))) 1000000))))))
 (affine-gaps grids grid square 6
  "Align both lists. Each gap run of length k costs k+2 and a mismatched diagonal costs 4. Minimize cost."
  (begin
    (define (cost a b last)
      (cond ((null? a) (if (null? b) 0 (+ (length b) (if (= last 2) 0 2))))
            ((null? b) (+ (length a) (if (= last 1) 0 2)))
            (else (min (+ (if (= last 1) 1 3) (cost (cdr a) b 1))
                       (+ (if (= last 2) 1 3) (cost a (cdr b) 2))
                       (+ (if (= (car a) (car b)) 0 4) (cost (cdr a) (cdr b) 0))))))
    (define (align a b) (cost a b 0))))
 (common-embeddings grids grid square 6
  "Count pairs of nonempty equal subsequences, distinguishing positions on both sides."
  (define (count a b)
    (if (or (null? a) (null? b)) 0
        (+ (+ (count (cdr a) b) (count a (cdr b)))
           (if (= (car a) (car b)) 1 (- 0 (count (cdr a) (cdr b))))))))
 (rotating-ledgers branches numbers linear 10
  "Start two balances at zero. For each x either add x to the first or rotate (a,b) to (b+x,-a). Maximize final a-b."
  (begin
    (define (play xs a b)
      (if (null? xs) (- a b)
          (let ((v (car xs)) (tail (cdr xs)))
            (max (play tail (+ a v) b) (play tail (+ b v) (- 0 a))))))
    (define (score xs) (play xs 0 0))))
 (subset-dispersion branches signed linear 10
  "Split positions between two bins. Sum the squared difference of bin sums over all labeled assignments."
  (begin
    (define (split xs a b)
      (if (null? xs) (* (- a b) (- a b))
          (+ (split (cdr xs) (+ a (car xs)) b) (split (cdr xs) a (+ b (car xs))))))
    (define (dispersion xs) (split xs 0 0))))
 (skip-switch branches signed linear 10
  "Start at zero in add mode. Skip and toggle mode or consume with the current sign. Sum final squares over all histories."
  (begin
    (define (walk xs mode total)
      (if (null? xs) (* total total)
          (if (= mode 0)
              (+ (walk (cdr xs) 1 total) (walk (cdr xs) 0 (+ total (car xs))))
              (+ (walk (cdr xs) 0 total) (walk (cdr xs) 1 (- total (car xs)))))))
    (define (energy xs) (walk xs 0 0)))))
