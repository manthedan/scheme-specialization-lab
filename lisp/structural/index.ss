;; A parameterized query represents a function from requested keys to
;; answers. Split its one-cell derivative into a generic translation
;; and a possible exceptional point. Pick storage after that split.
(define (index-equations defs shape . membership?)
  (define (one live?)
    (define (project op v)
      (cond
        [(equal? v '#(rows))
         (case op
           [(null?) (not live?)] [(pair?) live?]
           [else
            (unless live? (rec-reject "unguarded list projection" op))
            (case op
              [(car) (if (eq? shape 'pair) '#(entry) 'value)]
              [(cdr) '#(tail)]
              [else (rec-reject "unsupported list observation" op)])])]
        [(equal? v '#(entry))
         (case op [(car) 'key] [(cdr) 'value] [else (rec-reject "expected a record field" op)])]
        [else (rec-reject "bad record projection" op)]))
    (define (invoke f args)
      (unless (equal? args '(#(tail) wanted))
        (rec-reject "expected the same query key on the tail" args))
      (if (null? membership?) 'old '(prior)))
    (apply struct-unfold defs (car defs) (list '#(rows) 'wanted) project invoke membership?))
  (unless (= 1 (length defs)) (rec-reject "expected a single indexed query" defs))
  (list (one #f) (one #t)))
(define (index-occurs? x e)
  (or (eq? x e) (and (pair? e) (exists (lambda (t) (index-occurs? x t)) e))))
(define (index-pivot e)
  (and (pair? e)
       (or (and (eq? (car e) '=)
                (let ([other (cond [(eq? (cadr e) 'wanted) (caddr e)]
                                   [(eq? (caddr e) 'wanted) (cadr e)] [else #f])])
                  (and other (not (index-occurs? 'old other)) (not (index-occurs? 'wanted other)) other)))
           (exists index-pivot (cdr e)))))
(define (index-case e pivot match?)
  (define (walk t)
    (cond
      [(eq? t 'wanted) (if match? pivot t)]
      [(or (not (pair? t)) (equal? t '(prior))) t]
      [(and pivot (or (equal? t (list '= 'wanted pivot)) (equal? t (list '= pivot 'wanted)))) match?]
      [(eq? (car t) 'if) (struct-if (walk (cadr t)) (walk (caddr t)) (walk (cadddr t)))]
      [else
       (let ([a (walk (cadr t))] [b (walk (caddr t))])
         (case (car t)
           [(+) (term+ a b)] [(*) (term* a b)]
           [(-) (if (equal? b 0) a (list '- a b))]
           [else (struct-scalar (car t) (list a b))]))]))
  (walk e))
(define (derive-index defs shape)
  (let* ([terms (index-equations defs shape)] [base (car terms)] [step (cadr terms)]
         [pivot (index-pivot step)] [miss (index-case step pivot #f)] [hit (index-case step pivot #t)])
    (define (translation t)
      (cond [(eq? t 'old) 0]
            [(and (pair? t) (eq? (car t) '+) (eq? (cadr t) 'old)) (caddr t)]
            [(and (pair? t) (eq? (car t) '+) (eq? (caddr t) 'old)) (cadr t)]
            [(and (pair? t) (eq? (car t) '-) (eq? (cadr t) 'old)) (list '- 0 (caddr t))]
            [else #f]))
    (unless (and (exact-real? base) (not (index-occurs? 'wanted miss))
                 (not (index-occurs? 'wanted hit)))
      (rec-reject "cannot isolate the requested key" step))
    (let ([shift (translation miss)])
      (unless (and shift (not (index-occurs? 'old shift)))
        (rec-reject "other keys do not share an additive update" miss))
      (let ([key (and (not (equal? hit miss)) pivot)])
        (vector 'index defs shape base key shift hit
                (cond [(not key) 'scalar] [(equal? shift 0) 'point-map] [else 'offset-map]))))))
(define (discover-index source)
  (let ([defs (struct-definitions source 2)])
    (guard (why [(error? why) (derive-index defs 'pair)]) (derive-index defs 'number))))
(define (index-layout p) (vector-ref p 7))
(define (index-rule p)
  (let ([fields (if (eq? 'pair (vector-ref p 2))
                    '((key (car entry)) (value (cdr entry))) '((value entry)))])
    `(lambda (entry)
       (let ,fields (cons ,(vector-ref p 4)
                          (cons ,(vector-ref p 5) (lambda (old) ,(vector-ref p 6))))))))
(define (index-empty p) (vector p (vector-ref p 3) #f))
(define (index-size state) (avl-n (vector-ref state 2)))
(define (index-query state k)
  (unless (exact-real? k) (error 'index-query "expected exact numeric key" k))
  (+ (vector-ref state 1) (avl-get (vector-ref state 2) k)))
(define (index-inserter p)
  (define rule (guest-result (start (index-rule p))))
  (lambda (entry state)
    (unless (if (eq? 'pair (vector-ref p 2))
                (and (pair? entry) (exact-real? (car entry)) (exact-real? (cdr entry)))
                (exact-real? entry))
      (error 'index-push "input does not match record shape" entry))
    (let* ([parts (guest-result (apply-value rule entry '()))]
           [k (car parts)] [base (+ (vector-ref state 1) (cadr parts))] [root (vector-ref state 2)])
      (vector p base
        (if k
            (let* ([old (index-query state k)]
                   [new (guest-result (apply-value (cddr parts) old '()))])
              (avl-put root k (- new base)))
            root)))))
(define (index-push state entry)
  ((index-inserter (vector-ref state 0)) entry state))
(define (index-build p entries)
  (fold-right (index-inserter p) (index-empty p) entries))

;; Compile a whole repeated-query workload back to guest Lisp. Arbitrary
;; keys use a persistent hash table. A declared dense integer universe
;; [0,width) also admits direct array addressing. All key generation and
;; queries must respect that contract when width is supplied.
(define (index-batch-program p . width)
  (define dense? (pair? width))
  (define init (if dense? `(make-array ,(car width) 0) '(empty-hash)))
  (define (get m k) (if dense? `(array-ref ,m ,k) `(hash-get ,m ,k 0)))
  (define update
    (if (eq? 'scalar (index-layout p))
        '(cons base table)
        `(let ((key (car info)) (old (+ (car saved) ,(get 'table 'key)))
               (new ((cdr (cdr info)) old)))
           (cons base (,(if dense? 'array-set 'hash-put) table key (- new base))))))
  `(lambda (rows)
     (lambda (queries)
       (let ((rule ,(index-rule p))
             (s ((rec build (xs)
                   (if (null? xs) (cons ,(vector-ref p 3) ,init)
                       (let ((saved (build (cdr xs))) (table (cdr saved))
                             (info (rule (car xs))) (base (+ (car saved) (car (cdr info)))))
                         ,update))) rows)))
         ((rec answer-all (qs)
            (if (null? qs) '()
                (cons ,(if (eq? 'scalar (index-layout p)) '(car s)
                           `(+ (car s) ,(get '(cdr s) '(car qs))))
                      (answer-all (cdr qs))))) queries)))))
