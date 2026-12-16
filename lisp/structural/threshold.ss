;; Interpret a binary function on the empty list and a cons. Each read
;; names the SAME tail function, evaluated at the indicated parameter.
(define (suffix-equations defs boolean?)
  (define (unfold live?)
    (define (project op v)
      (unless (equal? v '#(xs)) (rec-reject "expected the current list" v))
      (case op
        [(null?) (not live?)] [(pair?) live?]
        [else
         (unless live? (rec-reject "unguarded suffix access" op))
         (case op [(car) 'value] [(cdr) '#(tail)] [else (rec-reject "bad suffix operation" op)])]))
    (define (invoke f args)
      (unless (and (equal? (car args) '#(tail)) (struct-number? (cadr args)))
        (rec-reject "expected a scalar query on the next suffix" args))
      (list (if boolean? 'probe 'read) (cadr args)))
    (apply struct-unfold defs (car defs) '(#(xs) wanted) project invoke (if boolean? '(#t) '())))
  (unless (and (<= 1 (length defs) 2) (= (length (cadar defs)) 2))
    (rec-reject "expected a binary helper and a unary entry" defs))
  (list (unfold #f) (unfold #t)))

;; Either request a fixed parameter on the whole list or combine
;; observations of the tail with the previous answer in an outer fold.
(define (suffix-client defs . include-current?)
  (define (unfold live?)
    (define (project op v)
      (unless (equal? v '#(xs)) (rec-reject "bad outer list" v))
      (case op
        [(null?) (not live?)] [(pair?) live?]
        [else
         (unless live? (rec-reject "unguarded outer access" op))
         (case op [(car) 'value] [(cdr) '#(tail)] [else (rec-reject "bad outer operation" op)])]))
    (define (invoke f args)
      (let ([tail? (equal? (car args) '#(tail))])
        (cond [(and tail? (eq? f (cadr defs))) 'old]
              [(and (eq? f (car defs)) (struct-number? (cadr args))
                    (or tail? (and live? (pair? include-current?) (equal? (car args) '#(xs)))))
               (if tail? (list 'read (cadr args)) (list 'read (cadr args) 'current))]
              [else (rec-reject "expected a shrinking outer call or a scalar query" args)])))
    (struct-unfold defs (cadr defs) '(#(xs)) project invoke))
  (or (suffix-entry defs)
      (let ([base (unfold #f)] [step (unfold #t)])
        (unless (and (exact-real? base) (index-occurs? 'read step))
          (rec-reject "missing tail lookup" step))
        (list 'fold base step))))

(define (suffix-entry defs)
  (let* ([d (cadr defs)] [e (caddr d)])
    (and (list? e) (= (length e) 3) (eq? (car e) (caar defs))
         (eq? (cadr e) (caadr d)) (exact-real? (caddr e))
         (list 'at (caddr e)))))

;; Split an equation on a comparison with the query. Require the miss
;; case to preserve the old answer and the hit case to add or maximize
;; one contribution independent of the query. That contribution may
;; itself depend on other queries on the previous suffix.
(define (discover-threshold source . batch?)
  (define defs (struct-definitions source (if (null? batch?) 1 2)))
  (define eqs (suffix-equations defs #f))
  (define (split t)
    (and (pair? t)
         (or (and (memq (car t) '(< =))
                  (let* ([left? (eq? (cadr t) 'wanted)]
                         [key (if left? (caddr t) (cadr t))])
                    (and (or left? (eq? (caddr t) 'wanted))
                         (not (index-occurs? 'wanted key)) (not (index-occurs? 'read key))
                         (list t key (cond [(eq? (car t) '=) 'point] [left? 'above] [else 'below])))))
             (exists split (cdr t)))))
  (define test (split (cadr eqs)))
  (define (specialize e truth)
    (define (walk t)
      (cond [(equal? t (car test)) truth] [(not (pair? t)) t]
            [(eq? (car t) 'if) (struct-if (walk (cadr t)) (walk (caddr t)) (walk (cadddr t)))]
            [(eq? (car t) '+) (term+ (walk (cadr t)) (walk (caddr t)))]
            [else (cons (car t) (map walk (cdr t)))]))
    (walk e))
  (unless (if (null? batch?) (= 2 (length defs)) (= 1 (length defs)))
    (rec-reject "bad range client" source))
  (unless (and (equal? (car eqs) 0) test) (rec-reject "no threshold with zero seed" eqs))
  (let* ([hit (specialize (cadr eqs) #t)] [miss (specialize (cadr eqs) #f)]
         [op (and (pair? hit) (memq (car hit) '(+ max)) (car hit))]
         [prior '(read wanted)]
         [weight (and op (cond [(equal? (cadr hit) prior) (caddr hit)]
                               [(equal? (caddr hit) prior) (cadr hit)] [else #f]))])
    (unless (and weight (not (index-occurs? 'wanted weight))
                 (or (equal? miss prior)
                     (and (eq? op 'max) (member miss '((max (read wanted) 0) (max 0 (read wanted)))))))
      (rec-reject "cannot factor a point or half-line update" eqs))
    (vector 'threshold defs (caddr test) op (cadr test) weight (if (null? batch?) (suffix-client defs) '(batch)))))

(define (threshold-program p)
  (define point? (eq? (vector-ref p 2) 'point))
  (define sum? (eq? (vector-ref p 3) '+))
  (define client (vector-ref p 6))
  (define at? (memq (car client) '(at batch)))
  (define (probe k)
    (if point? `(hash-get table ,k 0)
        (list (if (eq? (vector-ref p 2) 'above)
                  (if sum? 'sum-above 'peak-above) (if sum? 'sum-below 'peak-below)) 'table k)))
  (define (emit t)
    (cond [(eq? t 'old) '(car state)] [(not (pair? t)) t]
          [(eq? (car t) 'read) (probe (emit (cadr t)))]
          [else (cons (car t) (map emit (cdr t)))]))
  (define init (if point? '(empty-hash) '(empty-ordered)))
  (define write
    (if point? `(hash-put table k (,(vector-ref p 3) ,(probe 'k) weight))
        `(,(if sum? 'ordered-add 'ordered-raise) table k weight)))
  (define fold
    `((rec build (xs)
        (if (null? xs) ,(if at? init `(cons ,(cadr client) ,init))
            (let ((state (build (cdr xs))) (value (car xs))
                  (table ,(if at? 'state '(cdr state)))
                  (k ,(vector-ref p 4)) (weight ,(emit (vector-ref p 5))))
              ,(if at? write `(cons ,(emit (caddr client)) ,write)))))
      input))
  (case (car client)
    [(batch)
     `(lambda (input) (lambda (queries)
        (let ((table ,fold))
          ((rec answer (qs)
             (if (null? qs) '() (cons ,(probe '(car qs)) (answer (cdr qs))))) queries))))]
    [(at) `(lambda (input) (let ((table ,fold)) ,(probe (cadr client))))]
    [else `(lambda (input) (car ,fold))]))

;; F(x:xs,k) = F(xs,k+d(x)) + [k+h(x)=c(x)] w(x).
;; Invariant F(xs,k) = table[k+offset]. A translation of every query
;; requires one scalar addition, not a traversal of all existing keys.
(define (discover-moving-index source)
  (define defs (struct-definitions source 1))
  (define eqs (suffix-equations defs #f))
  (define step (cadr eqs))
  (define (item? e) (not (or (index-occurs? 'wanted e) (index-occurs? 'read e))))
  (define (delta e)
    (cond [(eq? e 'wanted) 0]
          [(and (pair? e) (eq? (car e) '+) (eq? (caddr e) 'wanted) (item? (cadr e))) (cadr e)]
          [(and (pair? e) (eq? (car e) '+) (eq? (cadr e) 'wanted) (item? (caddr e))) (caddr e)]
          [(and (pair? e) (eq? (car e) '-) (eq? (cadr e) 'wanted) (item? (caddr e)))
           (list '- 0 (caddr e))]
          [else #f]))
  (unless (and (= 2 (length defs)) (equal? (car eqs) 0) (pair? step) (eq? (car step) '+))
    (rec-reject "expected additive query" step))
  (let* ([terms (cdr step)]
         [read (find (lambda (e) (and (pair? e) (eq? (car e) 'read))) terms)]
         [shift (and read (delta (cadr read)))]
         [bonus (find (lambda (e) (and (pair? e) (eq? (car e) 'if))) terms)]
         [test (and bonus (cadr bonus))]
         [client (suffix-client defs #t)])
    (unless (and shift (pair? test) (eq? (car test) '=) (equal? (cadddr bonus) 0)
                 (item? (caddr bonus)) (eq? 'fold (car client)))
      (rec-reject "expected a translated call and conditional contribution" step))
    (let* ([a (cadr test)] [b (caddr test)]
           [h (if (item? a) (delta b) (delta a))] [c (if (item? a) a b)])
      (unless (and h (item? c)) (rec-reject "could not isolate the exceptional key" test))
      (vector 'moving-index defs shift (list '- c h) (caddr bonus) client))))

(define (moving-index-program p)
  (define client (vector-ref p 5))
  (define (emit t)
    (cond [(eq? t 'old) '(car state)] [(not (pair? t)) t]
          [(eq? (car t) 'read)
           (if (pair? (cddr t)) `(hash-get updated (+ new-offset ,(emit (cadr t))) 0)
               `(hash-get table (+ offset ,(emit (cadr t))) 0))]
          [else (cons (car t) (map emit (cdr t)))]))
  `(lambda (input)
     (car ((rec walk (xs)
             (if (null? xs) (cons ,(cadr client) (cons 0 (empty-hash)))
                 (let ((state (walk (cdr xs))) (value (car xs))
                       (offset (car (cdr state))) (table (cdr (cdr state)))
                       (new-offset (+ offset ,(vector-ref p 2)))
                       (k (+ new-offset ,(vector-ref p 3)))
                       (updated (hash-put table k (+ (hash-get table k 0) ,(vector-ref p 4)))))
                   (cons ,(emit (caddr client)) (cons new-offset updated)))))
           input))))
