;; Independently check the transition invariant. For each slot, split the
;; emitted update into H(new) + sum c_j s_j. Compare H with B(0,new)
;; and sum c_j B_j(i,x) with B(i+1,x) as formal polynomials. Use the
;; binomial theorem here so this check does not call the shift algorithm.
(define (verified-updates? plan)
  (guard (ex [else #f])
    (case (vector-ref plan 0)
      [(recursive-summary) (verified-recursive-updates? plan)]
      [(finite-summary) (verified-finite-updates? plan)]
      [(cons-summary) (verified-polynomial-updates? plan)]
      [else #f])))
(define (verified-polynomial-updates? plan)
  (define (binomial-shift p)
    (fold-left
      (lambda (out t)
        (let ([n (length (filter (lambda (x) (eq? x 'index)) (car t)))]
              [xs (remq 'index (car t))])
          (let expand ([k 0] [choose 1] [result out])
            (if (> k n) result
                (expand (+ k 1) (/ (* choose (- n k)) (+ k 1))
                        (p+ result (poly-term (append (make-list k 'index) xs)
                                             (* choose (cdr t)))))))))
      '() p))
  (define (decode e)
    (cond [(exact-real? e) (pconst e)] [(symbol? e) (pvar e)]
          [(and (list? e) (= (length e) 3) (memq (car e) '(+ - *)))
           ((case (car e) [(+) p+] [(-) p-] [(*) p*]) (decode (cadr e)) (decode (caddr e)))]
          [else (error 'verify "invalid update" e)]))
  (guard (ex [else #f])
    (let* ([rows (summary-basis plan)] [slots (map cons (summary-slots plan) rows)])
      (define (head? t) (for-all (lambda (x) (eq? x 'item)) (car t)))
      (define (combine total t)
        (let ([row (and (= (length (car t)) 1) (assq (caar t) slots))])
          (unless row (error 'verify "nonlinear or unknown slot" t))
          (p+ total (pscale (cdr t) (cdr row)))))
      (define (valid? row update)
        (let ([u (decode update)])
          (and (for-all (lambda (t) (for-all (lambda (x) (memq x '(index item))) (car t))) row)
               (equal? (filter head? u) (filter head? row))
               (equal? (fold-left combine '() (remp head? u)) (binomial-shift row)))))
      (and (eq? (vector-ref plan 0) 'cons-summary)
           (= (length rows) (length (summary-updates plan)))
           (for-all valid? rows (summary-updates plan))))))
