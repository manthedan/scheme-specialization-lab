;; Interpret one constructor case of a pure definition. Domain-specific
;; projections and recursive calls name observations. Everything else is
;; ordinary scalar syntax. No host evaluation of user-supplied source.
(define (struct-definitions source arity)
  (let ([defs (rec-definitions source arity)])
    (when (assq 'length defs) (rec-reject "length is reserved in structural queries" source))
    defs))

;; Expand length in the reference program so the meter sees the full scan.
(define (struct-original defs)
  (define (lower e)
    (cond [(not (pair? e)) e]
          [(eq? (car e) 'let)
           `(let ,(map (lambda (b) (list (car b) (lower (cadr b)))) (cadr e))
              ,(lower (caddr e)))]
          [(eq? (car e) 'length)
           (let ([f (gensym "size")] [x (gensym "list")])
             `((rec ,f (,x) (if (null? ,x) 0 (+ 1 (,f (cdr ,x))))) ,(lower (cadr e))))]
          [else (map lower e)]))
  (recursive-batch-source
    (map (lambda (d) (list (car d) (cadr d) (lower (caddr d)))) defs)))

(define (struct-number? x)
  (or (exact-real? x) (symbol? x)
      (and (pair? x) (memq (car x) '(+ - * min max read))
           #t)
      (and (pair? x) (eq? (car x) 'if) (struct-number? (caddr x)))))
(define (struct-boolean? x)
  (or (boolean? x)
      (and (pair? x) (or (memq (car x) '(< = prior probe))
                         (and (eq? (car x) 'if) (struct-boolean? (caddr x)))))))
(define (struct-scalar op xs)
  (unless (and (= (length xs) 2) (for-all struct-number? xs))
    (rec-reject "expected binary numeric operation" (cons op xs)))
  (if (for-all exact-real? xs) (perform op xs) (cons op xs)))
(define (struct-if test a b)
  (cond [(boolean? test) (if test a b)]
        [(not (and (struct-boolean? test)
                   (or (and (struct-number? a) (struct-number? b))
                       (and (struct-boolean? a) (struct-boolean? b)))))
         (rec-reject "ill-typed conditional" (list test a b))]
        [(equal? a b) a]
        [else (list 'if test a b)]))
(define (struct-unfold defs d values project invoke . boolean-result?)
  (define fuel 12000)
  (define (walk e env)
    (define (sub x) (walk x env))
    (set! fuel (- fuel 1))
    (when (negative? fuel) (rec-reject "constructor analysis budget exceeded" (car d)))
    (cond
      [(symbol? e) (lookup e env)]
      [(or (exact-real? e) (boolean? e)) e]
      [else
       (case (car e)
         [(let)
          (let bind ([bs (cadr e)] [rho env])
            (if (null? bs) (walk (caddr e) rho)
                (let ([v (walk (cadar bs) rho)] [name (caar bs)])
                  (when (or (assq name defs) (eq? name 'length))
                    (rec-reject "binding shadows a function" name))
                  (bind (cdr bs) (cons (cons name v) rho)))))]
         [(if)
          (unless (= 4 (length e)) (rec-reject "bad conditional" e))
          (let ([v (sub (cadr e))])
            (if (boolean? v) (sub (if v (caddr e) (cadddr e)))
                (struct-if v (sub (caddr e)) (sub (cadddr e)))))]
         [(car cdr null? pair? number? length)
          (unless (= 2 (length e)) (rec-reject "bad projection" e))
          (project (car e) (sub (cadr e)))]
         [(+ - * < = max min) (struct-scalar (car e) (map sub (cdr e)))]
         [else
          (let ([f (assq (car e) defs)])
            (unless (and f (memq d (memq f defs)) (= (length (cadr f)) (length (cdr e))))
              (rec-reject "expected a pure call of the right arity" e))
            (invoke f (map sub (cdr e))))])]))
  (let ([r (walk (caddr d) (map cons (cadr d) values))])
    (unless ((if (null? boolean-result?) struct-number? struct-boolean?) r)
      (rec-reject "unexpected query result type" r))
    r))

;; Rebuild the scalar expression with a particular storage interpretation.
(define (struct-render e vars read-at)
  (define budget 20000)
  (define (go t)
    (set! budget (- budget 1))
    (when (negative? budget) (rec-reject "generated expression too large" 'render))
    (cond [(symbol? t) (lookup t vars)]
          [(not (pair? t)) t]
          [(eq? (car t) 'read) (apply read-at (cdr t))]
          [else (cons (car t) (map go (cdr t)))]))
  (go e))
(define (struct-reads terms)
  (define seen '())
  (define (add . key)
    (unless (member key seen) (set! seen (cons key seen))))
  (for-each
    (lambda (t)
      (struct-render t '((x . x) (y . y) (i . i) (j . j) (leaf . leaf)
                         (key . key) (value . value) (wanted . wanted) (old . old)) add))
    terms)
  (reverse seen))
(define (structural-original p) (struct-original (vector-ref p 1)))
