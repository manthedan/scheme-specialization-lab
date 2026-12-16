;; Compile sum_{x in xs, y in ys} K(x,y) with K known and both bags
;; unknown. Only pure polynomials on exact rationals are admitted.
;; A symbolic value is a sparse list of (coefficient x-degree y-degree).
(define (exact-scalar? v) (and (rational? v) (exact? v)))

(define (polynomial-terms kernel)
  (define (insert term terms)
    (cond [(zero? (car term)) terms]
          [(null? terms) (list term)]
          [(equal? (cdr term) (cdar terms))
           (let ([sum (+ (car term) (caar terms))])
             (if (zero? sum) (cdr terms)
                 (cons (cons sum (cdr term)) (cdr terms))))]
          [else (cons (car terms) (insert term (cdr terms)))]))
  (define (add a b) (fold-right insert b a))
  (define (multiply a b)
    (fold-right
      (lambda (t result)
        (add (map (lambda (u)
                    (list (* (car t) (car u)) (+ (cadr t) (cadr u)) (+ (caddr t) (caddr u))))
                  b)
             result))
      '() a))
  (define (symbolic e)
    (cond [(eq? e 'x) '((1 1 0))]
          [(eq? e 'y) '((1 0 1))]
          [(exact-scalar? e) (insert (list e 0 0) '())]
          [(and (list? e) (= (length e) 3) (memq (car e) '(+ - *)))
           (let ([a (symbolic (cadr e))] [b (symbolic (caddr e))])
             (case (car e)
               [(+) (add a b)]
               [(-) (add a (multiply '((-1 0 0)) b))]
               [(*) (multiply a b)]))]
          [else (error 'polynomial-terms "expected exact literals, x, y and binary + - *" e)]))
  (symbolic kernel))

;; In the lab's two-stage Scheme. At specialization time s is a list of
;; monomials. At runtime x is the pair (xs . ys). The distributive law
;; factors each monomial into two sums, each over only one bag.
(define sum-interpreter
  '(cond
     [(null? s) (lift '0)]
     [else
      (later +
        (later * (lift (caar s))
          (later * (later moment (lift (cadar s)) (later car x))
                   (later moment (lift (caddar s)) (later cdr x))))
        (walk (cdr s)))]))

;; Produce plain Scheme. Both versions validate the same domain and use
;; the same fold. No calls to the specializer remain in the hot loop.
(define (pair-source kernel mode)
  (define terms (polynomial-terms kernel))
  (define body
    (case mode
      [(nested)
       `(fold-left
          (lambda (total x)
            (fold-left (lambda (acc y) (+ acc ,kernel)) total ys))
          0 xs)]
      [(factored)
       `(let ([x (cons xs ys)]
              [moment (lambda (k vs)
                        (fold-left (lambda (acc v) (+ acc (expt v k))) 0 vs))])
          ,(mix sum-interpreter terms))]
      [else (error 'pair-source "unknown method" mode)]))
  `(lambda (xs ys)
     (let ([valid? (lambda (v) (and (rational? v) (exact? v)))])
       (unless (and (for-all valid? xs) (for-all valid? ys))
         (error 'pair-sum "expected exact rational inputs"))
       ,body)))

(define (compile-pair-sum kernel) (eval (pair-source kernel 'factored)))

;; Interpret the same residual program against saved moments. The snapshot
;; is two association lists. Its keys come from the surviving monomials.
(define (pair-summary kernel)
  (define terms (polynomial-terms kernel))
  (define (empty select)
    (fold-left (lambda (acc term)
                 (let ([k (select term)])
                   (if (assv k acc) acc (cons (cons k 0) acc))))
               '() terms))
  (cons (empty cadr) (empty caddr)))

(define (pair-insert summary side v)
  (define (bump sums)
    (map (lambda (kv) (cons (car kv) (+ (cdr kv) (expt v (car kv))))) sums))
  (unless (exact-scalar? v) (error 'pair-insert "expected exact rational" v))
  (case side
    [(x) (cons (bump (car summary)) (cdr summary))]
    [(y) (cons (car summary) (bump (cdr summary)))]
    [else (error 'pair-insert "expected x or y" side)]))

(define (compile-pair-query kernel)
  (let ([code (mix sum-interpreter (polynomial-terms kernel))])
    (eval `(lambda (x)
             (let ([moment (lambda (k sums)
                             (cond [(assv k sums) => cdr]
                                   [else (error 'pair-query "missing power sum" k)]))])
               ,code)))))
