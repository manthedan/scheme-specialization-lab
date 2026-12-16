;; Discrete derivative of the indicator of a read interval. Write
;; sum[lo,hi) as P(hi)-P(lo). After a unit translation, only the
;; differences P(x+1)-P(x) at its two boundaries remain.
(define (life-change demand)
  (define (at offset) (if (equal? offset 0) 'old 'incoming))
  (define (boundary term)
    (list (car term) (at (cadr term)) (cadr term)))
  (define terms (map boundary (list (list 1 (life-width demand)) '(-1 0))))
  (derive-require (pair? (assq 'reads demand)) "no read support")
  (list terms (fold-right (lambda (t e) (term+ (term* (car t) (cadr t)) e)) 0 terms)))
(define (life-roll defs extent op)
  (define demand (life-span extent))
  (define diff (life-change demand))
  (define emit? (eq? op 'cons))
  (define width (case (life-width demand) [(half) life-half] [(parameter) 'width]
                      [else (rec-reject "unsupported span" demand)]))
  (define step
    (life-rec 'step '(a b sum)
      `(if (null? b) ,(if emit? '(cons sum b) 'sum)
           (,op sum (step (cdr a) (cdr b)
                     (+ sum ,(derive-subst (cadr diff) '((old car a) (incoming car b)))))))))
  (define seed
    (life-rec 'init '(xs k total)
      `(if (= k 0) (,step input xs total)
           ,(let ([more '(init (cdr xs) (- k 1) (+ total (car xs)))])
              (if emit? `(if (null? xs) xs ,more) more)))))
  (define run `(,seed input ,width 0))
  (life-plan defs 'live-difference
    (list (list 'demand demand) (list 'boundaries (car diff)) (list 'delta (cadr diff)) (list 'reduce op))
    `(lambda (input) ,(if emit? `(lambda (width) (if (< width 1) '() ,run)) run))))
