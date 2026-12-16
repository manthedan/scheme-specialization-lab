(begin
  (define (mass t)
    (if (number? t) t (+ (mass (car t)) (mass (cdr t)))))
  (define (best-subtree t)
    (if (number? t) t
        (max (mass t) (best-subtree (car t)) (best-subtree (cdr t))))))
