;; name, source, input generator, target growth, shared comparison size.
;; The compiler sees only the source. Budgets and answers live here.
(define challenges
  '((nonadjacent     "examples/nonadjacent.scm"        line    linear  16)
    (trading         "examples/trades.scm"             prices  linear  12)
    (positive-run    "examples/longest-run.scm"        line    linear  128)
    (max-subarray    "challenges/max-subarray.scm"     line    linear  128)
    (stair-cost      "challenges/min-stairs.scm"       line    linear  16)
    (climbing        "challenges/climbing.scm"         line    linear  16)
    (edit-distance   "examples/edit-distance.scm"      grid    square  7)
    (common-subseq   "examples/common-subsequence.scm" grid    square  8)
    (paths           "examples/lattice-paths.scm"      grid    square  8)
    (subseq-count    "challenges/subsequences.scm"     repeats square  7)
    (deletion-cost   "challenges/deletion-cost.scm"    grid    square  8)
    (diameter        "examples/tree-diameter.scm"      tree    linear  128)
    (subtree-sum     "examples/subtree-sum.scm"        tree    linear  128)
    (frequency       "examples/frequency.scm"          keys    linear  128)
    (subtotal        "examples/by-key.scm"             records linear  128)
    (outside         "examples/except.scm"             records linear  128)
    (mismatches      "challenges/mismatches.scm"       grid    linear  128)
    (two-sum         "challenges/two-sum.scm"          unique    linear  32)
    (inversions      "challenges/inversions.scm"       line    n-log-n 32)
    (subset          "challenges/subset.scm"           line    linear  10)))
(define (query-batch? kind) (memq kind '(keys records)))
(define (binary-task? kind) (or (query-batch? kind) (memq kind '(grid repeats))))
(define (challenge-args kind n)
  (case kind
    [(line) (list (make-list n 1))]
    [(unique) (list (map (lambda (i) (+ i 10)) (iota n)))]
    [(prices) (list (map (lambda (x) (modulo x 2)) (iota n)))]
    [(grid) (list (make-list n 1) (make-list n 2))]
    [(repeats) (list (make-list (* 2 n) 1) (make-list n 1))]
    [(tree) (list (fold-right cons 1 (make-list n 1)))]
    [(keys) (list (iota n) (reverse (iota n)))]
    [(records) (list (map (lambda (i) (cons i (+ i 1))) (iota n)) (reverse (iota n)))]))
(define (challenge-answer name n)
  (define (choose a b)
    (let loop ([i 1] [v 1])
      (if (> i b) v (loop (+ 1 i) (/ (* v (+ (- a b) i)) i)))))
  (case name
    [(nonadjacent stair-cost) (quotient (+ n 1) 2)]
    [(trading) (quotient n 2)]
    [(positive-run max-subarray edit-distance mismatches) n]
    [(climbing) (let loop ([k n] [a 1] [b 1]) (if (zero? k) a (loop (- k 1) b (+ a b))))]
    [(common-subseq inversions) 0]
    [(paths subseq-count) (choose (* 2 n) n)]
    [(deletion-cost) (* 3 n)]
    [(diameter subtree-sum) (+ n 1)]
    [(frequency) (make-list n 1)]
    [(subtotal) (reverse (map add1 (iota n)))]
    [(outside) (map (lambda (x) (- (/ (* n (+ n 1)) 2) x)) (reverse (map add1 (iota n))))]
    [(two-sum) #f] [(subset) (>= n 13)]))
(define (challenge-samples kind)
  (define (words depth)
    (if (zero? depth) '(())
        (let ([tails (words (- depth 1))])
          (cons '() (apply append (map (lambda (x) (map (lambda (t) (cons x t)) tails)) '(1 4 5)))))))
  (case kind
    [(tree) (map list '(1 -1 (1 . 2) ((4 . -7) . 8) (1 . (2 . (3 . -4))) ((1 . 2) . (3 . 4))))]
    [(grid repeats)
     (let ([w (words 2)]) (apply append (map (lambda (x) (map (lambda (y) (list x y)) w)) w)))]
    [(records keys)
     (map (lambda (xs) (list (if (eq? kind 'keys) xs (map (lambda (x i) (cons x (- i 1))) xs (iota (length xs))))
                             '(0 1 2 4 5 5))) (words 3))]
    [(prices) (map list (words 3))]
    [else (map list (cons '(-4 0 2 -1 3) (words 3)))]))
