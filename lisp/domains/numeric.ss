;; A reduction between two optional components. Intersect the interval
;; with the arithmetic progression and retain its first and last members.
(define (reduce-product v)
  (let ([r (component v 'interval)] [c (component v 'congruence)])
    (if (not (and r c)) v
        (let* ([a (car c)] [m (cdr c)]
               [lo (if (zero? m) a (+ (car r) (modulo (- a (car r)) m)))]
               [hi (if (zero? m) a (- (cdr r) (modulo (- (cdr r) a) m)))])
          (cond [(not (<= (car r) lo hi (cdr r))) 'bottom]
                [(and (= lo (car r)) (= hi (cdr r))) v]
                [else (put-component v 'interval (cons lo hi))])))))
;; Finite closed integer intervals. Reuse the lab's arithmetic and guard
;; rules. Widen an unstable interval to top after the iteration delay.
(define (ai-interval-guard env test taken? args)
  (let* ([ranges (map (lambda (b) (cons (car b) (component (cdr b) 'interval))) env)]
         [more (refine ranges test taken?)])
    (let loop ([xs more] [out env])
      (if (eq? xs ranges) out
          (let* ([key (caar xs)] [binding (assq key env)]
                 [narrowed (put-component (cdr binding) 'interval (cdr (assq key more)))])
            (loop (cdr xs) (cons (cons key (reduce-product narrowed)) out)))))))
(define interval-domain
  (make-domain 'interval
    (lambda (op args data env)
      (define (r a) (component a 'interval))
      (case op
        [(literal) (and (int-literal? data) (cons data data))]
        [(integer) (cons (cadr data) (caddr data))]
        [(random) (and (cadr data) (cons 0 (cadr data)))]
        [(min max)
         (let ([a (r (car args))] [b (r (cadr args))] [f (if (eq? op 'max) max min)])
           (and a b
                (let ([lo (f (car a) (car b))] [hi (f (cdr a) (cdr b))])
                  (if (= lo hi) (make-proof lo) (cons lo hi)))))]
        [(+ - *)
         (let ([v (arithmetic-range op (r (car args)) (r (cadr args)))])
           (if (and v (= (car v) (cdr v))) (make-proof (car v)) v))]
        [(< =)
         (let ([v (prove op (r (car args)) (r (cadr args)))])
           (and (boolean? v) (make-proof v)))]
        [else #f]))
    hull same-fact ai-interval-guard))

;; r + mZ, m=0 for the singleton r and m=1 for all integers.
(define (residue r m) (cons (if (zero? m) r (modulo r m)) m))
(define (join-residue a b)
  (residue (car a) (gcd (cdr a) (cdr b) (- (car a) (car b)))))
(define congruence-domain
  (simple-domain 'congruence
    (lambda (op args data env)
      (case op
        [(literal) (and (int-literal? data) (cons data 0))]
        [(integer random) '(0 . 1)]
        [(+ - * =)
         (let ([a (component (car args) 'congruence)] [b (component (cadr args) 'congruence)])
           (and a b
             (let ([x (car a)] [m (cdr a)] [y (car b)] [n (cdr b)])
               (case op
                 [(+ -) (residue ((if (eq? op '+) + -) x y) (gcd m n))]
                 [(*) (residue (* x y) (gcd (* x n) (* y m) (* m n)))]
                 [(=) (let ([g (gcd m n)])
                        (cond [(zero? g) (make-proof (= x y))]
                              [(not (zero? (modulo (- x y) g))) (make-proof #f)]
                              [else #f]))]))))]
        [else #f]))
    join-residue))

;; Symbolic expressions only represent exact arithmetic. Fresh draws get
;; distinct names. Structural equality is a proof only in this fragment.
(define (exact-real? n) (and (rational? n) (exact? n)))
(define (small-tree? obj fuel)
  (cond [(not (pair? obj)) #t] [(zero? fuel) #f]
        [else (and (small-tree? (car obj) (- fuel 1)) (small-tree? (cdr obj) (- fuel 1)))]))
(define symbolic-domain
  (simple-domain 'symbolic
    (lambda (op args data env)
      (case op
        [(literal) (and (exact-real? data) data)]
        [(random integer) (car data)]
        [(+ - * < =)
         (let ([a (component (car args) 'symbolic)] [b (component (cadr args) 'symbolic)])
           (and a b
                (cond [(and (equal? a b) (memq op '(- < =)))
                       (make-proof (case op [(-) 0] [(<) #f] [else #t]))]
                      [(memq op '(< =)) #f]
                      [(and (eq? op '+) (equal? b 0)) a]
                      [(and (eq? op '*) (equal? b 1)) a]
                      [else (let ([e (list op a b)]) (and (small-tree? e 16) e))])))]
        [else #f]))
    same-fact))

;; Canonical sparse multivariate polynomials. A monomial is the sorted
;; list of its indeterminates (with repetition), paired with a coefficient.
;; Empty list = zero. Reuse these exact operations in domain discovery.
(define (indeterminate<? x y)
  (cond [(and (gensym? x) (gensym? y)) (string<? (gensym->unique-string x) (gensym->unique-string y))]
        [(gensym? x) #f] [(gensym? y) #t]
        [else (string<? (symbol->string x) (symbol->string y))]))
(define (mono<? a b)
  (cond [(null? a) (pair? b)] [(null? b) #f]
        [(eq? (car a) (car b)) (mono<? (cdr a) (cdr b))]
        [else (indeterminate<? (car a) (car b))]))
(define (poly-term vars c) (if (zero? c) '() (list (cons vars c))))
(define (pconst c) (poly-term '() c))
(define (pvar x) (poly-term (list x) 1))
(define (p+ a b)
  (cond [(null? a) b] [(null? b) a]
        [(equal? (caar a) (caar b))
         (append (poly-term (caar a) (+ (cdar a) (cdar b))) (p+ (cdr a) (cdr b)))]
        [(mono<? (caar a) (caar b)) (cons (car a) (p+ (cdr a) b))]
        [else (cons (car b) (p+ a (cdr b)))]))
(define (pscale k p)
  (if (zero? k) '() (map (lambda (t) (cons (car t) (* k (cdr t)))) p)))
(define (p- a b) (p+ a (pscale -1 b)))
(define (p* a b)
  (fold-left
    (lambda (out t)
      ;; Lexicographic order can change when a factor is inserted
      ;; into two monomials of different degrees. Restore it before merge.
      (p+ out
          (list-sort (lambda (x y) (mono<? (car x) (car y)))
            (map (lambda (u)
                   (cons (list-sort indeterminate<? (append (car t) (car u))) (* (cdr t) (cdr u)))) b))))
    '() a))
(define (p-number p)
  (cond [(null? p) 0] [(and (null? (caar p)) (null? (cdr p))) (cdar p)] [else #f]))
(define (poly-transfer op args data env)
  (case op
    [(literal) (and (exact-real? data) (pconst data))]
    [(random integer) (pvar (car data))]
    [(+ - * = <)
     (let ([a (component (car args) 'polynomial)] [b (component (cadr args) 'polynomial)])
       (and a b
            (or (not (eq? op '*)) (<= (* (length a) (length b)) 128))
            (let* ([p ((case op [(+) p+] [(*) p*] [else p-]) a b)] [k (p-number p)])
              (cond [k (make-proof (case op [(=) (= k 0)] [(<) (< k 0)] [else k]))]
                    [(memq op '(= <)) #f]
                    [(and (<= (length p) 64) (for-all (lambda (t) (<= (length (car t)) 12)) p)) p]
                    [else #f]))))]
    [else #f]))
(define polynomial-domain (simple-domain 'polynomial poly-transfer same-fact))
