;; Minimum-cost separating set. The first integer is the mask of
;; outstanding obligations. Each subsequent pair gives a feature's
;; cost and the mask of obligations it would leave unsolved.
(begin
  (define (choose xs missing)
    (if (= missing 0) 0
        (if (null? xs) 1152921504606846976
            (min (choose (cddr xs) missing)
                 (+ (car xs) (choose (cddr xs) (bits-and missing (cadr xs))))))))
  (define (solve xs) (choose (cdr xs) (car xs))))
