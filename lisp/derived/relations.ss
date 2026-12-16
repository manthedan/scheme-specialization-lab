;; Finite order abstraction. Three ranks realize every weak order of
;; three exact scalars, including ties. No arithmetic on ranks is allowed.
(define rel-cases '(< = >))
(define (rel-of x y) (cond [(< x y) '<] [(= x y) '=] [else '>]))
(define rel-triples
  (let ([ranks '(0 1 2)])
    (apply append
      (map (lambda (x)
             (apply append (map (lambda (y) (map (lambda (z) (list x y z)) ranks)) ranks)))
           ranks))))
(define (rel-set xs) (filter (lambda (r) (memq r xs)) rel-cases))
(define (rel-type e)
  (define (typed? x t) (eq? (rel-type x) t))
  (cond [(memq e '(z arg)) 'key] [(boolean? e) 'bool] [(not (pair? e)) #f]
        [(memq (car e) '(< = min max))
         (and (= (length e) 3) (typed? (cadr e) 'key) (typed? (caddr e) 'key)
              (if (memq (car e) '(< =)) 'bool 'key))]
        [(derive-form? e 'if 3)
         (and (typed? (cadr e) 'bool)
              (let ([t (rel-type (caddr e))]) (and t (typed? (cadddr e) t) t)))]
        [else #f]))
(define (rel-run e z arg)
  (define (go t)
    (cond [(eq? t 'z) z] [(eq? t 'arg) arg] [(boolean? t) t]
          [(eq? (car t) 'if) (go (if (go (cadr t)) (caddr t) (cadddr t)))]
          [else (perform (car t) (map go (cdr t)))]))
  (go e))
(define (rel-replace tree from to)
  (cond [(equal? tree from) to]
        [(pair? tree) (cons (car tree) (map (lambda (x) (rel-replace x from to)) (cdr tree)))]
        [else tree]))
(define (rel-number? e vars)
  (or (exact-real? e) (and (symbol? e) (memq e vars))
      (and (pair? e) (memq (car e) '(+ - * min max)) (= (length e) 3)
           (for-all (lambda (x) (rel-number? x vars)) (cdr e)))))

;; A key transition may compare the prior key with one opaque, local
;; numeric expression. Factor it out before interpreting order types.
(define (rel-factor e)
  (define arg #f)
  (define (walk t)
    (cond [(rel-number? t '(item))
           (derive-require (or (not arg) (equal? arg t)) "multiple independent item projections")
           (set! arg t) 'arg]
          [(pair? t) (cons (car t) (map walk (cdr t)))]
          [else t]))
  (let ([term (walk e)])
    (derive-require (eq? (rel-type term) 'key) "not an order selector")
    (list term (or arg 'item))))

;; Infer reachable key bounds relative to a literal seed. Decide, for
;; each order class, where a record goes after the simultaneous map.
;; Refuse a class if its destination cannot be proved unambiguously.
(define (rel-transfer selector fixed?)
  (define (start c x) (rel-run selector (if fixed? c x) x))
  (define reach
    (let close ([known '()])
      (let ([more (rel-set
                    (map (lambda (v)
                           (apply (lambda (h c x)
                                    (rel-of (if (memq (rel-of h c) known)
                                                (rel-run selector h x) (start c x)) c)) v))
                         rel-triples))])
        (let ([next (rel-set (append known more))])
          (if (equal? known next) known (close next))))))
  (define rows
    (map (lambda (cmp)
           (let ([actions
                  (filter values
                    (map (lambda (v)
                           (apply
                             (lambda (h c x)
                               (let ([k (start c x)] [out (rel-run selector h x)])
                                 (and (memq (rel-of h c) reach) (eq? cmp (rel-of h k))
                                      (cond [(= out k) 'join] [(= out h) 'stay]
                                            [else 'other])))) v))
                         rel-triples))])
             (derive-require (or (null? actions)
                                 (and (not (memq 'other actions))
                                      (for-all (lambda (a) (eq? a (car actions))) actions)))
                             "insufficient order information")
             ;; An impossible case may use any extension. Use identity.
             (cons cmp (if (null? actions) (if (eq? cmp '=) 'join 'stay) (car actions)))))
         rel-cases))
  (list reach rows))

;; Greatest forward simulation. Can a match by y always be matched by x,
;; leaving related successor keys? Skips leave the same pair unchanged.
(define (rel-simulation guard step)
  (define (failure xs relation)
    (apply (lambda (x y v)
             (and (rel-run guard y v)
                  (or (not (rel-run guard x v))
                      (not (memq (rel-of (rel-run step x v) (rel-run step y v)) relation)))))
           xs))
  (let loop ([relation rel-cases] [rejected '()])
    (let* ([bad (filter (lambda (xs)
                          (and (memq (rel-of (car xs) (cadr xs)) relation) (failure xs relation)))
                        rel-triples)]
           [remove (rel-set (map (lambda (xs) (rel-of (car xs) (cadr xs))) bad))])
      (if (null? remove) (list relation (reverse rejected))
          (loop (remp (lambda (r) (memq r remove)) relation)
                (cons (list remove (car bad)) rejected))))))
