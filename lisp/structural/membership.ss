;; A helper whose empty answer is false, whose hit answer is true,
;; and whose miss is exactly the old answer describes membership in
;; the image of a key expression. Fuse its set with the outer fold.
(define (discover-membership source)
  (define defs (struct-definitions source 1))
  (define nested? (= (length defs) 3))
  ;; A middle function can carry an extra, invariant query parameter.
  ;; Its caller then sees an ordinary binary predicate on a suffix.
  (define (client live? middle? helper caller)
    (define (project op v)
      (unless (equal? v '#(rows)) (rec-reject "expected current list" v))
      (case op
        [(null?) (not live?)] [(pair?) live?]
        [else
         (unless live? (rec-reject "unguarded list projection" op))
         (case op [(car) 'value] [(cdr) '#(tail)] [else (rec-reject "bad projection" op)])]))
    (define (invoke f args)
      (unless (equal? (car args) '#(tail)) (rec-reject "expected tail call or lookup" args))
      (cond [(and (eq? f helper) (struct-number? (cadr args))) (list 'probe (cadr args))]
            [(and (eq? f caller) (or (not middle?) (eq? (cadr args) 'wanted))) '(prior)]
            [else (rec-reject "expected an invariant parameter and a scalar query" args)]))
    (struct-unfold defs caller (if middle? '(#(rows) wanted) '(#(rows))) project invoke #t))
  (unless (equal? (map (lambda (f) (length (cadr f))) defs) (if nested? '(2 2 1) '(2 1)))
    (rec-reject "expected a binary helper, optional middle scan and unary entry" source))
  (let* ([equations (index-equations (list (car defs)) 'number #t)]
         [step (cadr equations)] [pivot (index-pivot step)]
         [base (client #f nested? (car defs) (cadr defs))]
         [update (client #t nested? (car defs) (cadr defs))])
    (unless (and pivot (not (index-occurs? 'prior pivot))
                 (eq? #f (car equations))
                 (eq? #t (index-case step pivot #t))
                 (equal? '(prior) (index-case step pivot #f))
                 (boolean? base) (index-occurs? 'probe update))
      (rec-reject "cannot establish the membership equations" source))
    (if nested?
        (let ([start (client #f #f (cadr defs) (caddr defs))]
              [next (client #t #f (cadr defs) (caddr defs))])
          (unless (and (boolean? start) (index-occurs? 'probe next))
            (rec-reject "expected a caller of the inner scan" next))
          (vector 'membership defs pivot base update start next))
        (vector 'membership defs pivot base update))))
(define (membership-program p)
  (define (emit e outer?)
    (cond [(not (pair? e)) e]
          [(eq? (car e) 'probe) (if outer? (list 'query '(cdr xs) (cadr e))
                                   (list 'set-has? 'seen (cadr e)))]
          [(eq? (car e) 'prior) (if outer? '(scan (cdr xs)) '(car state))]
          [else (cons (car e) (map (lambda (t) (emit t outer?)) (cdr e)))]))
  (define body
    `(car ((rec fold (xs)
             (if (null? xs) (cons ,(vector-ref p 3) (empty-set))
                 (let ((value (car xs)) (state (fold (cdr xs))) (seen (cdr state)))
                   (cons ,(emit (vector-ref p 4) #f) (set-add seen ,(vector-ref p 2))))))
           input)))
  (if (= (vector-length p) 5) `(lambda (input) ,body)
      `(let ((query (lambda (input) (lambda (wanted) ,body))))
         (rec scan (xs)
           (if (null? xs) ,(vector-ref p 5)
               (let ((value (car xs))) ,(emit (vector-ref p 6) #t)))))))
