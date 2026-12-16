;; Short-input specifications for the sixty new tasks. These run in Chez
;; on the original values, without the guest reader, lowering or compiler.
;; Enumeration here is intentional. Only the small examples use it.
(define (all-choices xs)
  (if (null? xs) '(())
      (let ([s (all-choices (cdr xs))])
        (append s (map (lambda (t) (cons (car xs) t)) s)))))
(define (sum-of xs) (apply + xs))
(define (times-true pred xs) (length (filter pred xs)))
(define (best-of xs) (apply max 0 xs))
(define (shortest-of xs) (if (null? xs) 0 (apply min xs)))
(define (all-slices xs)
  (apply append (map (lambda (i)
                       (map (lambda (j) (list-head (list-tail xs i) (- j i)))
                            (from-to (+ 1 i) (+ 1 (length xs)))))
                     (iota (length xs)))))
(define (list-without xs i) (append (list-head xs i) (list-tail xs (add1 i))))
(define (all-prefixes xs)
  (map (lambda (i) (list-head xs (add1 i))) (iota (length xs))))
(define (alternate? xs)
  (or (null? xs) (for-all (lambda (x y) (not (= x y))) (cdr xs) (list-head xs (- (length xs) 1)))))
(define (leaves t) (if (number? t) (list t) (append (leaves (car t)) (leaves (cdr t)))))
(define (all-leaf-orders t)
  (if (number? t) (list (list t))
      (let ([a (all-leaf-orders (car t))] [b (all-leaf-orders (cdr t))])
        (apply append
          (map (lambda (l)
                 (apply append (map (lambda (r) (list (append l r) (append r l))) b))) a)))))
(define (neighbor-indices xs i pred)
  (filter (lambda (j) (pred (list-ref xs j) (list-ref xs i))) (from-to (+ i 1) (length xs))))
(define (batch-answer rows keys combine)
  (map (lambda (k) (combine (map cdr (filter (lambda (r) (= k (car r))) rows)))) keys))

;; A forward table indexed by position. Each legal edge contributes to
;; the next entry. The same traversal counts paths or minimizes cost.
(define (tile-table xs strides combine initial unreachable weight)
  (let* ([n (length xs)] [v (make-vector (add1 n) unreachable)])
    (vector-set! v 0 initial)
    (do ([i 0 (add1 i)]) ((= i n) (vector-ref v n))
      (for-each
        (lambda (k)
          (when (<= (+ i k) n)
            (let ([w (weight (list-head (list-tail xs i) k))])
              (when w (vector-set! v (+ i k)
                        (combine (vector-ref v (+ i k)) (+ w (vector-ref v i))))))))
        strides))))

(define (easy-answer name xs ys)
  (case name
    [(running-balances) (map sum-of (all-prefixes xs))]
    [(backwards) (reverse xs)]
    [(push-zeros) (append (filter (lambda (v) (not (zero? v))) xs) (filter zero? xs))]
    [(right-champions) (map (lambda (i) (apply max -1 (list-tail xs (+ i 1)))) (iota (length xs)))]
    [(alternating-run) (best-of (map length (filter alternate? (all-slices xs))))]
    [(until-zero)
     (map (lambda (i) (let ([tail (list-tail xs i)])
                        (- (length tail) (length (or (memv 0 tail) '()))))) (iota (length xs)))]
    [(keep-last) (fold-left (lambda (acc x) (append (remv x acc) (list x))) '() xs)]
    [(first-singleton) (or (find (lambda (x) (= 1 (times-true (lambda (y) (= x y)) xs))) xs) 0)]
    [(balance-points)
     (times-true (lambda (i) (= (sum-of (list-head xs i)) (sum-of (list-tail xs (add1 i)))))
                 (iota (length xs)))]
    [(minimum-credit) (- (apply min 0 (map sum-of (all-prefixes xs))))]
    [(key-energy) (batch-answer xs ys (lambda (vs) (sum-of (map (lambda (v) (* v v)) vs))))]
    [(key-debts) (batch-answer xs ys (lambda (vs) (- (apply min 0 vs))))]
    [(keys-present) (map (lambda (k) (if (memv k xs) 1 0)) ys)]
    [(zip-distance)
     (let ([n (min (length xs) (length ys))])
       (sum-of (map abs (map - (list-head xs n) (list-head ys n)))))]
    [(is-subsequence) (and (member xs (all-choices ys)) #t)]
    [(first-leaf)
     (let bfs ([front (list xs)] [d 0])
       (if (exists number? front) d (bfs (append (map car front) (map cdr front)) (+ d 1))))]
    [(reflect-tree)
     (let mirror ([t xs]) (if (pair? t) (cons (mirror (cdr t)) (mirror (car t))) t))]
    [(broken-bridge) (tile-table xs '(1 2) + 1 0 (lambda (tile) (and (zero? (car tile)) 0)))]
    [(three-strides) (tile-table xs '(1 2 3) + 1 0 (lambda (_) 0))]
    [(suffix-votes) (times-true positive? (map sum-of (all-prefixes (reverse xs))))]
    [else (error 'easy "missing answer" name)]))

;; Traverse prefix pairs in row-major order, independently of the
;; compiler's suffix recurrence and rolling storage.
(define (prefix-table xs ys cell)
  (let* ([n (length xs)] [m (length ys)] [width (+ 1 m)]
         [v (make-vector (* (+ n 1) width))])
    (define (at i j) (vector-ref v (+ j (* i width))))
    (do ([i 0 (add1 i)]) ((> i n) (at n m))
      (do ([j 0 (add1 j)]) ((> j m))
        (vector-set! v (+ j (* i width)) (cell i j at))))))
(define (edit-answer xs ys swaps?)
  (define (same? i j) (= (list-ref xs (- i 1)) (list-ref ys (- j 1))))
  (define ins (if swaps? 1 2))
  (prefix-table xs ys
    (lambda (i j at)
      (cond [(zero? i) (* j ins)] [(zero? j) i]
            [else
             (min (+ (at i (- j 1)) ins) (+ (at (- i 1) j) 1)
                  (+ (at (- i 1) (- j 1))
                     (if swaps? (if (same? i j) 0 1)
                         (abs (- (list-ref xs (- i 1)) (list-ref ys (- j 1))))))
                  (if (and swaps? (> i 1) (> j 1) (same? i (- j 1)) (same? (- i 1) j))
                      (+ 1 (at (- i 2) (- j 2))) 1000000))]))))
(define (medium-answer name xs ys)
  (define (indices) (iota (length xs)))
  (define (slices) (all-slices xs))
  (case name
    [(product-except-self) (map (lambda (i) (apply * (list-without xs i))) (indices))]
    [(fair-cuts)
     (times-true (lambda (i) (<= (apply max (list-head xs i)) (apply min (list-tail xs i))))
                 (from-to 1 (length xs)))]
    [(negative-stretches) (times-true (lambda (s) (negative? (apply * s))) (slices))]
    [(longest-balanced-bits)
     (best-of (map length (filter (lambda (s) (= (length s) (* 2 (sum-of s)))) (slices))))]
    [(even-square-mass)
     (sum-of (map (lambda (s) (expt (sum-of s) 2)) (filter (lambda (s) (even? (length s))) (slices))))]
    [(closest-repeat)
     (shortest-of (map (lambda (s) (sub1 (length s)))
                       (filter (lambda (s) (and (pair? (cdr s)) (= (car s) (car (last-pair s))))) (slices))))]
    [(prefix-repairs)
     (- (length xs) (best-of (map length (filter (lambda (s) (for-all (lambda (p) (>= (sum-of p) 0))
                                                                       (all-prefixes s)))
                                                  (all-choices xs)))))]
    [(twice-caught)
     (map (lambda (i) (let ([js (neighbor-indices xs i <)])
                        (if (< (length js) 2) -1 (list-ref xs (cadr js))))) (indices))]
    [(collision-times)
     (map (lambda (i) (let ([js (neighbor-indices xs i <=)]) (if (null? js) 0 (- (car js) i)))) (indices))]
    [(overtake-bill) (sum-of (map (lambda (s) (max 0 (- (car (last-pair s)) (car s)))) (slices)))]
    [(hiring-threshold)
     (map (lambda (k) (sum-of (map (lambda (r) (if (>= (car r) k) (max 0 (cdr r)) 0)) xs))) ys)]
    [(matching-runs)
     (let ([runs (fold-left (lambda (acc r) (if (and (pair? acc) (= (car acc) (car r))) acc
                                               (cons (car r) acc))) '() xs)])
       (map (lambda (k) (times-true (lambda (v) (= v k)) runs)) ys))]
    [(no-three)
     (best-of (map (lambda (is) (sum-of (map (lambda (i) (list-ref xs i)) is)))
                   (filter (lambda (is) (not (exists (lambda (i) (and (memv (+ i 1) is) (memv (+ i 2) is))) is)))
                           (all-choices (indices)))))]
    [(stair-waiver) (- (sum-of xs)
                       (best-of (map (lambda (i) (+ (list-ref xs i) (list-ref xs (+ i 1))))
                                     (from-to 1 (- (length xs) 1)))))]
    [(alternating-colors) (sub1 (times-true alternate? (all-choices xs)))]
    [(pair-or-pay)
     (tile-table xs '(1 2) min 0 1000000 (lambda (tile) (abs (apply - tile))))]
    [(asymmetric-edit) (edit-answer xs ys #f)]
    [(bounded-weaves)
     (let ([n (length xs)] [m (length ys)])
       (prefix-table xs ys
         (lambda (i j at)
           (if (= 0 i j) 1
               (+ (if (and (> i 0) (or (= j m) (<= (list-ref xs (- i 1)) (add1 (list-ref ys j)))))
                      (at (- i 1) j) 0)
                  (if (and (> j 0) (or (= i n) (<= (list-ref ys (- j 1)) (add1 (list-ref xs i)))))
                      (at i (- j 1)) 0))))))]
    [(subtree-variance)
     (let ([vs (leaves xs)])
       (- (* (length vs) (sum-of (map (lambda (x) (* x x)) vs))) (expt (sum-of vs) 2)))]
    [(flip-to-sort) (and (member (sort < (leaves xs)) (all-leaf-orders xs)) #t)]
    [else (error 'medium "missing answer" name)]))

;; Solve interval problems by trying the *first* operation on a shrinking
;; list. The submitted programs choose the last operation in each interval.
(define (merge-answer xs)
  (if (< (length xs) 2) 0
      (apply min
        (map (lambda (i)
               (let ([v (+ (list-ref xs i) (list-ref xs (+ 1 i)))])
                 (+ v (merge-answer (append (list-head xs i) (cons v (list-tail xs (+ i 2))))))))
             (iota (sub1 (length xs)))))))
(define (burst-answer xs)
  (let ([v (append '(1) xs '(1))])
    (best-of
      (map (lambda (i)
             (+ (apply * (list-head (list-tail v i) 3)) (burst-answer (list-without xs i))))
           (iota (length xs))))))
(define (camera-count t)
  ;; A postorder greedy cover. Install a camera when a child needs one.
  (define cameras 0)
  (define (visit t)
    (if (number? t) 'needs
        (let* ([a (visit (car t))] [b (visit (cdr t))])
          (cond [(or (eq? a 'needs) (eq? b 'needs)) (set! cameras (add1 cameras)) 'camera]
                [(or (eq? a 'camera) (eq? b 'camera)) 'covered]
                [else 'needs]))))
  (let ([root (visit t)]) (+ cameras (if (eq? root 'needs) 1 0))))
(define (matching-answer t)
  ;; Number every edge by its child in a heap layout, then enumerate
  ;; subsets of edges with disjoint endpoint sets.
  (define (edges t i)
    (if (number? t) '()
        (let ([l (* 2 i)] [r (+ 1 (* 2 i))])
          (append (list (cons l (abs (sum-of (leaves (car t)))))
                        (cons r (abs (sum-of (leaves (cdr t))))))
                  (edges (car t) l) (edges (cdr t) r)))))
  (define (legal? es)
    (let ([vs (append (map car es) (map (lambda (e) (quotient (car e) 2)) es))])
      (= (length vs) (length (union vs)))))
  (best-of (map (lambda (es) (sum-of (map cdr es))) (filter legal? (all-choices (edges t 1))))))
(define (trade-answer xs)
  (define trades
    (apply append (map (lambda (i) (map (lambda (j) (list i j (- (list-ref xs j) (list-ref xs i) 1)))
                                         (from-to (+ 1 i) (length xs)))) (iota (length xs)))))
  (best-of (map (lambda (first)
                  (+ (caddr first)
                     (best-of (map caddr (filter (lambda (s) (> (car s) (+ 1 (cadr first)))) trades)))))
                trades)))
(define (gap-answer xs ys)
  ;; Take the entire last gap in one step, so no previous-mode argument.
  (prefix-table xs ys
    (lambda (i j at)
      (if (= i j 0) 0
          (apply min
            (append (if (or (zero? i) (zero? j)) '()
                        (list (+ (at (- i 1) (- j 1))
                                 (if (= (list-ref xs (- i 1)) (list-ref ys (- j 1))) 0 4))))
                    (map (lambda (k) (+ (at k j) (- i k) 2)) (iota i))
                    (map (lambda (k) (+ (at i k) (- j k) 2)) (iota j))))))))
(define (ledger-answer xs)
  ;; Maxima of a-b, a+b, -a+b and -a-b over histories of the prefix.
  (let loop ([xs xs] [p 0] [q 0] [r 0] [s 0])
    (if (null? xs) p
        (let ([x (car xs)])
          (loop (cdr xs) (+ (max p q) x) (+ (max q r) x)
                (- (max r s) x) (- (max s p) x))))))
(define (switch-answer xs)
  ;; In coordinates relative to the mode, skip negates and take adds x.
  (let loop ([xs xs] [n 1] [total 0] [sq 0])
    (if (null? xs) sq
        (let ([x (car xs)])
          (loop (cdr xs) (* 2 n) (* n x) (+ (* 2 sq) (* 2 total x) (* n x x)))))))
(define (hard-answer name xs ys)
  (case name
    [(merge-piles) (merge-answer xs)]
    [(burst-chain) (burst-answer xs)]
    [(palindrome-pieces)
     (tile-table xs (from-to 1 (add1 (length xs))) min 0 1000000
                 (lambda (piece) (and (equal? piece (reverse piece)) 1)))]
    [(distinct-words) (length (fold-left (lambda (seen w) (if (member w seen) seen (cons w seen))) '() (all-choices xs)))]
    [(bracket-completions)
     (let loop ([xs xs] [depths '(0)])
       (if (null? xs) (times-true zero? depths)
           (loop (cdr xs)
                 (filter (lambda (d) (>= d 0))
                         (apply append (map (lambda (d) (map (lambda (v) (+ d v))
                                                         (if (zero? (car xs)) '(-1 1) (list (car xs)))))
                                            depths))))))]
    [(limited-exchange) (trade-answer xs)]
    [(tree-cameras) (camera-count xs)]
    [(fork-matching) (matching-answer xs)]
    [(slice-minima) (sum-of (map (lambda (s) (apply min s)) (all-slices xs)))]
    [(shortest-signed) (shortest-of (map length (filter (lambda (s) (>= (sum-of s) 7)) (all-slices xs))))]
    [(slice-band) (times-true (lambda (s) (<= -2 (sum-of s) 5)) (all-slices xs))]
    [(right-ranks) (map (lambda (i) (length (neighbor-indices xs i <))) (iota (length xs)))]
    [(weighted-chain)
     (best-of (map (lambda (s) (sum-of (map (lambda (v) (* v v)) s)))
                   (filter (lambda (s) (or (null? s) (apply < s))) (all-choices xs))))]
    [(increasing-paths)
     (let ([counts (make-eqv-hashtable)])
       (define (count k) (hashtable-ref counts k 0))
       (for-each (lambda (edge)
                   (hashtable-set! counts (car edge) (+ 1 (count (car edge)) (count (cdr edge)))))
                 (sort (lambda (a b) (> (car a) (car b))) xs))
       (map count ys))]
    [(transpose-edit) (edit-answer xs ys #t)]
    [(affine-gaps) (gap-answer xs ys)]
    [(common-embeddings)
     (let ([words (cdr (all-choices ys))])
       (sum-of (map (lambda (s) (times-true (lambda (w) (equal? s w)) words)) (cdr (all-choices xs)))))]
    [(rotating-ledgers) (ledger-answer xs)]
    [(subset-dispersion) (* (expt 2 (length xs)) (sum-of (map (lambda (x) (* x x)) xs)))]
    [(skip-switch) (switch-answer xs)]
    [else (error 'hard "missing answer" name)]))

(define (tier-answer t args)
  ((case (task-tier t) [(easy) easy-answer] [(medium) medium-answer] [(hard) hard-answer])
   (task-name t) (car args) (and (pair? (cdr args)) (cadr args))))
