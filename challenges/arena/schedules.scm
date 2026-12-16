((skip-one-practice prices linear 12
  ;; Choose one of two activities each day, but never repeat the first.
  (begin
    (define (score xs first-ok)
      (if (null? xs) 0 (max (+ 2 (score (cdr xs) #t))
                             (if first-ok (+ (car xs) (score (cdr xs) #f)) 0))))
    (define (best xs) (score xs #t))))
 (bandwidth-blocks positive linear 14
  ;; An adjacent pair costs its maximum, plus a coordination fee.
  (define (cost xs)
    (cond ((null? xs) 0) ((null? (cdr xs)) (car xs))
          (else (min (+ (car xs) (cost (cdr xs))) (+ (+ 2 (max (car xs) (cadr xs))) (cost (cddr xs))))))))
 (even-run-tilings bits linear 15
  ;; A gap can be tiled by a monomer or an all-zero block of four.
  (define (count xs)
    (if (null? xs) 1
        (+ (count (cdr xs))
           (if (and (pair? (cdr xs)) (pair? (cddr xs)) (pair? (cdr (cddr xs)))
                    (= 0 (+ (+ (car xs) (cadr xs)) (+ (car (cddr xs)) (cadr (cddr xs))))))
               (count (cddr (cddr xs))) 0)))))
 (three-colour-runs small linear 10
  ;; Change labels to 0, 1 or 2. Minimize replacements with unequal neighbors.
  (begin
    (define (cost xs last)
      (if (null? xs) 0
          (min (if (= last 0) 100000 (+ (if (= 0 (car xs)) 0 1) (cost (cdr xs) 0)))
               (if (= last 1) 100000 (+ (if (= 1 (car xs)) 0 1) (cost (cdr xs) 1)))
               (if (= last 2) 100000 (+ (if (= 2 (car xs)) 0 1) (cost (cdr xs) 2))))))
    (define (recolour xs) (cost xs -1))))
 (sign-runs signed linear 48
  (begin
    (define (run xs)
      (if (and (pair? (cdr xs)) (< (* (car xs) (cadr xs)) 0)) (+ 1 (run (cdr xs))) 1))
    (define (best xs) (if (null? xs) 0 (max (run xs) (best (cdr xs)))))))
 (inventory-cycle prices linear 10
  ;; Sell or buy at most one unit, with capacity two and free disposal.
  (begin
    (define (cash xs stock)
      (if (null? xs) 0
          (max (cash (cdr xs) stock)
               (if (= stock 2) 0 (- (cash (cdr xs) (+ stock 1)) (car xs)))
               (if (= stock 0) 0 (+ (car xs) (cash (cdr xs) (- stock 1)))))))
    (define (profit xs) (cash xs 0))))
 (equal-sum-splits numbers linear 48
  (begin
    (define (sum xs) (if (null? xs) 0 (+ (car xs) (sum (cdr xs)))))
    (define (split xs left)
      (if (or (null? xs) (null? (cdr xs))) 0
          (let ((next (+ left (car xs))))
            (+ (if (= next (sum (cdr xs))) 1 0) (split (cdr xs) next)))))
    (define (count xs) (split xs 0))))
 (best-day-pair prices linear 48
  ;; Minimum later purchase price, with at least one day of waiting.
  (begin
    (define (low xs) (if (null? xs) 1000000 (min (car xs) (low (cdr xs)))))
    (define (spread xs)
      (if (or (null? xs) (null? (cdr xs))) 0
          (max (- (car xs) (low (cddr xs))) (spread (cdr xs)))))))
 (budgeted-replacements bits linear 18
  ;; Longest consecutive ones after changing at most two zeros.
  (begin
    (define (prefix xs free)
      (cond ((null? xs) 0) ((= (car xs) 1) (+ 1 (prefix (cdr xs) free)))
            ((= free 0) 0) (else (+ 1 (prefix (cdr xs) (- free 1))))))
    (define (best xs) (if (null? xs) 0 (max (prefix xs 2) (best (cdr xs)))))))
 (pair-removal numbers linear 14
  ;; Remove a singleton at squared cost or a pair at squared sum cost.
  (define (charge xs)
    (if (null? xs) 0
        (let ((single (+ (* (car xs) (car xs)) (charge (cdr xs)))))
          (if (null? (cdr xs)) single
              (let ((s (+ (car xs) (cadr xs)))) (min single (+ (* s s) (charge (cddr xs)))))))))))
