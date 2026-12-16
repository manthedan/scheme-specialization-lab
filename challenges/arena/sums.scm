((target-signs signed square 10
  (begin
    (define (count xs r)
      (if (null? xs) (if (= 0 r) 1 0)
          (+ (count (cdr xs) (- r (car xs))) (count (cdr xs) (+ r (car xs))))))
    (define (ways xs) (count xs 3))))
 (exact-change small linear 11
  ;; Distinct physical coins, each may be used at most once.
  (begin
    (define (pay coins amount)
      (if (null? coins) (if (= amount 0) 1 0)
          (+ (pay (cdr coins) amount) (pay (cdr coins) (- amount (car coins))))))
    (define (ways xs) (pay xs 7))))
 (balanced-scales small square 10
  (begin
    (define (balance ws diff)
      (if (null? ws) (= diff 0)
          (or (balance (cdr ws) (+ diff (car ws))) (balance (cdr ws) (- diff (car ws))))))
    (define (can-split xs) (balance xs 0))))
 (two-of-each small linear 8
  (begin
    (define (fill xs left)
      (if (null? xs) (zero? left)
          (or (fill (cdr xs) left) (fill (cdr xs) (- left (car xs)))
              (fill (cdr xs) (- left (* 2 (car xs)))))))
    (define (possible xs) (fill xs 19))))
 (squared-budget numbers linear 10
  (begin
    (define (fits xs left)
      (if (null? xs) (= left 0)
          (or (fits (cdr xs) left) (fits (cdr xs) (- left (* (car xs) (car xs)))))))
    (define (can-spend xs) (fits xs 65))))
 (ternary-signed-count signed square 7
  (begin
    (define (ways xs need)
      (if (null? xs) (if (= need 0) 1 0)
          (+ (ways (cdr xs) need)
             (+ (ways (cdr xs) (- need (car xs))) (ways (cdr xs) (+ need (car xs)))))))
    (define (assign xs) (ways xs 0))))
 (packing-with-fee small linear 10
  ;; Pay one per chosen item in addition to its weight.
  (begin
    (define (full xs space)
      (if (null? xs) (= space 1)
          (or (full (cdr xs) space) (full (cdr xs) (- space (+ 1 (car xs)))))))
    (define (pack xs) (full xs 16))))
 (bounded-knapsack positive linear 12
  (begin
    (define (best xs cap)
      (if (null? xs) 0
          (if (< cap (car xs)) (best (cdr xs) cap)
              (max (best (cdr xs) cap) (+ (car xs) (best (cdr xs) (- cap (car xs))))))))
    (define (solve xs) (best xs 20))))
 (min-partition-gap small square 10
  (begin
    (define (gap xs d)
      (if (null? xs) (max d (- 0 d))
          (min (gap (cdr xs) (+ d (car xs))) (gap (cdr xs) (- d (car xs))))))
    (define (closest xs) (gap xs 0))))
 (target-cardinality small linear 10
  (begin
    (define (ways xs n k)
      (if (null? xs) (if (and (= n 0) (= k 0)) 1 0)
          (+ (ways (cdr xs) n k) (ways (cdr xs) (- n (car xs)) (- k 1)))))
    (define (count xs) (ways xs 3 3)))))
