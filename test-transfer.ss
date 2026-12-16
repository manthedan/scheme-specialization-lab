(load "experiments.ss")
(define (declines-transfer? src)
  (guard (ex [(discovery-miss? ex) #t]) (discover-transfer src) #f))
(define exercises (read-one "out/transfer/train.scm"))
(assert (= 20 (length exercises)))
(for-each
  (lambda (r)
    (let* ([source (cadr r)] [p (discover source)] [code (plan-program p)]
           [orig (structural-original p)] [bad (vector-copy p)])
      (assert (eq? 'path-summary (vector-ref p 0)))
      (assert (verified-transfer? p))
      (assert (guard (e [(discovery-miss? e) #t]) (discover-before-transfer source) #f))
      (for-each (lambda (xs)
                  (assert (equal? (guest-result (guest-call orig xs))
                                  (guest-result (guest-call code xs)))))
                '(() (1 0 -1) (0 0 -3 4 0 1) (1/2 -2 1 0) (3 1.5 -1)))
      ;; Perturb a nonzero query, then its transfer. Both must be rejected.
      (vector-set! bad 4 (map (lambda (_) '()) (vector-ref p 4)))
      (assert (not (verified-transfer? bad)))
      (vector-set! bad 4 (vector-ref p 4))
      (vector-set! bad 3 (cdr (vector-ref p 3)))
      (assert (not (verified-transfer? bad)))
      (assert (guard (e [else #t]) (transfer-program bad) #f))))
  exercises)
;; Adversarial edits to a development program. Don't admit a non-tail
;; transition, an effect, an unbounded control, or mixed aggregation.
(define (rewrite-one e x y)
  (cond [(equal? e x) y] [(pair? e) (map (lambda (a) (rewrite-one a x y)) e)] [else e]))
(let ([src (cadr (list-ref exercises 1))])
  (for-each (lambda (edit)
              (let ([edited (apply rewrite-one src edit)])
                (assert (not (equal? src edited)))
                (assert (declines-transfer? edited))))
            '(((cdr xs) xs) ((car xs) (clock))
              ((+ a (* v v)) (if (< a 0) a (+ a v)))
              ((score tail (+ a (* v v)) (- b v)) (+ (score tail a b) (score tail b a))))))
;; Negative scaling must flip the observed direction, never pass as
;; a positive weight multiplying a minimum.
(let* ([p (discover (cadr (list-ref exercises 1)))] [bad (vector-copy p)]
       [row (car (vector-ref p 4))] [t (car row)])
  (assert (= 2 (length (vector-ref p 2))))
  (vector-set! bad 4 (list (list (list (- 1 (car t)) (pscale -1 (cadr t)) (caddr t)))))
  (assert (not (verified-transfer? bad))))
(printf "Transfer checks passed on development programs, fallback inputs and corrupt certificates.~%")
