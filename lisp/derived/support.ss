;; A unit-shift stencil over nonnegative integer states. The seed has
;; support {0}. Zero-preserving updates can grow the support by at most
;; one position per row, even when input-dependent guards remove edges.
(define (derive-strip defs)
  (define initial (and (equal? '(2 1) (derive-signature defs)) (suffix-entry defs)))
  (define (nonnegative e)
    (derive-require (and (derive-form? e 'if 3) (equal? (cadr e) '(< wanted 0))
                         (equal? (caddr e) 0)) "missing lower boundary")
    (cadddr e))
  (define (stencil e)
    (cond [(equal? e 0) 0]
          [(derive-form? e 'read 1)
           (cond [(eq? (cadr e) 'wanted) 'mid]
                 [(member (cadr e) '((+ wanted 1) (+ 1 wanted))) 'right]
                 [(equal? (cadr e) '(- wanted 1)) 'left]
                 [else (rec-reject "non-unit shift" e)])]
          [(and (derive-form? e 'if 3) (local-term? (cadr e) '(value)))
           (list 'if (cadr e) (stencil (caddr e)) (stencil (cadddr e)))]
          [(and (pair? e) (memq (car e) '(+ - * min max))) (cons (car e) (map stencil (cdr e)))]
          [else (rec-reject "unproved support bound" e)]))
  (derive-require (and initial (integer? (cadr initial)) (>= (cadr initial) 0)) "expected natural start")
  (let* ([eqs (suffix-equations defs #f)] [base (nonnegative (car eqs))]
         [step (stencil (nonnegative (cadr eqs)))])
    (derive-require (and (derive-form? base 'if 3) (member (cadr base) '((= wanted 0) (= 0 wanted)))
                         (exact-real? (caddr base)) (equal? 0 (cadddr base))) "expected a point seed")
    (derived-plan 'support-strip defs (list (cadr initial) base step)
      `(lambda (input)
         (let ((row
                 ((rec build (xs)
                    (if (null? xs) (cons ,(caddr base) '())
                        (let ((value (car xs)) (prev (build (cdr xs))))
                          ((rec slide (window)
                             (let ((left (car window)) (tail (cdr window))
                                   (mid (if (null? tail) 0 (car tail)))
                                   (right (if (null? tail) 0 (if (null? (cdr tail)) 0 (car (cdr tail))))))
                               (cons ,step (if (null? tail) '() (slide tail)))))
                           (cons 0 prev))))) input)))
           ((rec at (xs) (lambda (n)
              (if (null? xs) 0 (if (= n 0) (car xs) (at (cdr xs) (- n 1))))))
            row ,(cadr initial)))))))

;; Product support for several independent residual budgets. The only
;; accepting terminal index is the origin. Check all decrements at run
;; time before truncating. On any negative or fractional shift, use the
;; source recurrence. Unroll only small products, regardless of input n.
(define (derive-box defs)
  (define f (car defs))
  (define dims (sub1 (length (cadr f))))
  (define vars (map slot-name (iota dims)))
  (define (unfold x)
    (derive-unfold defs f (cons x vars)
      (lambda (fun vs)
        (derive-require (equal? (car vs) '#(tail)) "expected tail transition")
        (cons 'read (cdr vs))) derive-project))
  (define (tests e)
    (cond [(and (derive-form? e 'if 3) (eq? (cadddr e) #f))
           (append (tests (cadr e)) (tests (caddr e)))]
          [(and (derive-form? e '= 2) (equal? (caddr e) 0) (memq (cadr e) vars)) (list (cadr e))]
          [else (rec-reject "expected origin predicate" e)]))
  (define (shift e z)
    (cond [(eq? e z) 0]
          [(and (derive-form? e '- 2) (eq? (cadr e) z) (local-term? (caddr e) '(item)))
           (derive-subst (caddr e) '((item . value)))]
          [else (rec-reject "not an independent decrement" e)]))
  (define (moves e)
    (cond [(derive-form? e '+ 2) (append (moves (cadr e)) (moves (caddr e)))]
          [(derive-form? e 'read dims) (list (map shift (cdr e) vars))]
          [else (rec-reject "expected additive alternatives" e)]))
  (derive-require (and (= (length defs) 2) (<= 2 dims 4)) "expected multiple budgets")
  ;; The fallback expands length into fresh recursive bindings. Even an
  ;; unreachable occurrence would make the saved code fail reconstruction.
  (derive-require (not (index-occurs? 'length (caddr f))) "length in budget fallback")
  (let* ([entry (cadr defs)] [call (caddr entry)] [base (unfold '#(nil))])
    (derive-require (and (derive-form? call (car f) (+ dims 1)) (eq? (cadr call) (caadr entry))
                         (for-all (lambda (v) (and (integer? v) (exact? v) (<= 0 v 31))) (cddr call))
                         (derive-form? base 'if 3) (equal? (cddr base) '(1 0))
                         (for-all (lambda (z) (memq z (tests (cadr base)))) vars))
                    "expected fixed bounds and a single accepting point")
    (let* ([caps (cddr call)] [widths (map add1 caps)] [n (apply * widths)] [edges (moves (unfold '#(xs)))])
      (define (at index shifts)
        (let loop ([k index] [stride 1] [ws widths] [ds shifts] [delta 0])
          (if (null? ws) `(array-ref prev (- ,index ,delta))
              (let* ([digit (modulo k (car ws))] [d (car ds)]
                     [rest (loop (quotient k (car ws)) (* stride (car ws)) (cdr ws) (cdr ds)
                                 (term+ delta (term* stride d)))])
                (if (equal? d 0) rest `(if (< ,digit ,d) 0 ,rest))))))
      (define (cell i) (fold-right term+ 0 (map (lambda (edge) (at i edge)) edges)))
      (derive-require (and (<= n 32) (<= 2 (length edges) 8)) "budget product too large")
      (derived-plan 'support-box defs (list caps edges)
        `(lambda (input)
           (if ,(natural-shifts? (apply append edges))
               (array-ref
                 ((rec build (xs)
                    (if (null? xs) (array-set (make-array ,n 0) 0 1)
                        (let ((prev (build (cdr xs))) (value (car xs)))
                          (list->array ,(derive-tuple (map cell (iota n)))))))
                  input) ,(sub1 n))
               (,(struct-original defs) input)))))))
