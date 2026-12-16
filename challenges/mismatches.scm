;; Count mismatches. Unmatched trailing elements also count.
(define (mismatches a b)
  (cond ((null? a) (length b))
        ((null? b) (length a))
        (else (+ (if (= (car a) (car b)) 0 1)
                 (mismatches (cdr a) (cdr b))))))
