;; (name family input growth shared-size specification source)
((running-balances lists numbers linear 48
  "Return all nonempty prefix sums, in order."
  (begin
    (define (raise xs x) (if (null? xs) xs (cons (+ x (car xs)) (raise (cdr xs) x))))
    (define (balances xs)
      (if (null? xs) xs (cons (car xs) (raise (balances (cdr xs)) (car xs)))))))
 (backwards lists unique linear 48
  "Reverse the list."
  (begin
    (define (snoc xs v) (if (null? xs) (cons v xs) (cons (car xs) (snoc (cdr xs) v))))
    (define (backwards xs) (if (null? xs) xs (snoc (backwards (cdr xs)) (car xs))))))
 (push-zeros lists zeros linear 48
  "Keep the nonzero elements in order and move every zero to the end."
  (begin
    (define (pad xs) (if (null? xs) (cons 0 xs) (cons (car xs) (pad (cdr xs)))))
    (define (move xs)
      (if (null? xs) xs (let ((tail (move (cdr xs))))
                          (if (= 0 (car xs)) (pad tail) (cons (car xs) tail)))))))
 (right-champions scans positive linear 64
  "Replace each element by the largest strictly to its right, or -1 if absent."
  (begin
    (define (high xs) (if (null? xs) -1 (max (car xs) (high (cdr xs)))))
    (define (replace xs) (if (null? xs) xs (cons (high (cdr xs)) (replace (cdr xs)))))))
 (alternating-run scans alternating linear 64
  "Find the length of the longest contiguous alternating bit string."
  (begin
    (define (run xs)
      (if (and (pair? (cdr xs)) (not (= (car xs) (cadr xs)))) (+ 1 (run (cdr xs))) 1))
    (define (best xs) (if (null? xs) 0 (max (run xs) (best (cdr xs)))))))
 (until-zero scans ones linear 64
  "For every position count the consecutive nonzeros starting there."
  (begin
    (define (run xs) (if (or (null? xs) (= 0 (car xs))) 0 (+ 1 (run (cdr xs)))))
    (define (lengths xs) (if (null? xs) xs (cons (run xs) (lengths (cdr xs)))))))
 (keep-last hashing unique linear 48
  "Deduplicate in order of last appearance."
  (begin
    (define (seen xs k) (and (pair? xs) (or (= k (car xs)) (seen (cdr xs) k))))
    (define (keep xs) (if (null? xs) xs (if (seen (cdr xs) (car xs)) (keep (cdr xs))
                                            (cons (car xs) (keep (cdr xs))))))))
 (first-singleton hashing paired linear 48
  "Return the first positive value occurring once, or zero."
  (begin
    (define (count xs k) (if (null? xs) 0 (+ (if (= k (car xs)) 1 0) (count (cdr xs) k))))
    (define (scan xs all) (cond ((null? xs) 0) ((= (count all (car xs)) 1) (car xs))
                                (else (scan (cdr xs) all))))
    (define (first xs) (scan xs xs))))
 (balance-points scans numbers linear 48
  "Count positions where the sums strictly to the left and right agree."
  (begin
    (define (sum xs) (if (null? xs) 0 (+ (car xs) (sum (cdr xs)))))
    (define (scan xs left)
      (if (null? xs) 0 (+ (if (= left (sum (cdr xs))) 1 0)
                          (scan (cdr xs) (+ left (car xs))))))
    (define (pivots xs) (scan xs 0))))
 (minimum-credit scans numbers linear 64
  "Find the smallest nonnegative opening balance that never goes below zero."
  (define (credit xs) (if (null? xs) 0 (max 0 (- (credit (cdr xs)) (car xs))))))
 (key-energy queries records linear 64
  "For each requested key sum the squares of its recorded values."
  (define (energy rows k)
    (if (null? rows) 0
        (let ((v (cdr (car rows))))
          (+ (if (= k (car (car rows))) (* v v) 0) (energy (cdr rows) k))))))
 (key-debts queries records linear 64
  "For each key give the magnitude of its most negative value, or zero."
  (define (debt rows k)
    (if (null? rows) 0 (let ((old (debt (cdr rows) k)))
                         (if (= k (car (car rows))) (max (- 0 (cdr (car rows))) old) old)))))
 (keys-present queries keys linear 64
  "Answer each membership request with 1 or 0."
  (define (present xs k)
    (if (null? xs) 0 (if (= k (car xs)) 1 (present (cdr xs) k)))))
 (zip-distance pairs grid linear 96
  "Sum absolute coordinate differences, stopping at the shorter vector."
  (define (distance xs ys)
    (if (or (null? xs) (null? ys)) 0
        (let ((d (- (car xs) (car ys)))) (+ (max d (- 0 d)) (distance (cdr xs) (cdr ys)))))))
 (is-subsequence pairs grid linear 96
  "Can deletions from the second sequence produce the first?"
  (define (fits xs ys)
    (cond ((null? xs) #t) ((null? ys) #f)
          ((= (car xs) (car ys)) (fits (cdr xs) (cdr ys))) (else (fits xs (cdr ys))))))
 (first-leaf trees tree linear 64
  "Return the fewest edges from the root to a leaf."
  (define (nearest t) (if (number? t) 0 (+ 1 (min (nearest (car t)) (nearest (cdr t)))))))
 (reflect-tree trees tree linear 64
  "Swap both children at every fork and preserve the leaf labels."
  (define (flip t) (if (number? t) t (cons (flip (cdr t)) (flip (car t))))))
 (broken-bridge choices bits linear 16
  "Cross from the first tile to just past the last by steps of one or two. Count routes avoiding ones."
  (define (cross xs)
    (cond ((null? xs) 1) ((= 1 (car xs)) 0) ((null? (cdr xs)) 1)
          (else (+ (cross (cdr xs)) (cross (cddr xs)))))))
 (three-strides choices small linear 13
  "Count ordered ways to cover the list with blocks of length one, two or three."
  (define (ways xs)
    (cond ((null? xs) 1) ((null? (cdr xs)) 1) ((null? (cddr xs)) 2)
          (else (+ (ways (cdr xs)) (+ (ways (cddr xs)) (ways (cdr (cddr xs)))))))))
 (suffix-votes scans signed linear 64
  "Count nonempty suffixes with more positive votes than negative votes. Zeros abstain."
  (begin
    (define (net xs) (if (null? xs) 0 (+ (car xs) (net (cdr xs)))))
    (define (wins xs) (if (null? xs) 0 (+ (if (positive? (net xs)) 1 0) (wins (cdr xs))))))))
