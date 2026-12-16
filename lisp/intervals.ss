;; Closed intervals of exact integers. #f means unknown (top), including
;; real values that could be NaN. Never treat a generic Num as an integer.
(define (int-literal? x) (and (integer? x) (exact? x)))
(define (hull a b)
  (and a b (cons (min (car a) (car b)) (max (cdr a) (cdr b)))))
(define (arithmetic-range op a b)
  (and a b
       (case op
         [(+) (cons (+ (car a) (car b)) (+ (cdr a) (cdr b)))]
         [(-) (cons (- (car a) (cdr b)) (- (cdr a) (car b)))]
         [(*)
          (let ([products (list (* (car a) (car b)) (* (car a) (cdr b))
                                (* (cdr a) (car b)) (* (cdr a) (cdr b)))])
            (cons (apply min products) (apply max products)))])))

;; Facts refer to the specializer's fresh names, never user binders.
(define (bounds e facts)
  (define (range x) (bounds x facts))
  (cond
    [(int-literal? e) (cons e e)]
    [(symbol? e) (cond [(assq e facts) => cdr] [else #f])]
    [(not (pair? e)) #f]
    [else
     (case (car e)
       [(random)
        ;; answer enforces this postcondition on every successful reply.
        (let ([b (range (cadr e))])
          (and b (positive? (cdr b)) (cons 0 (- (cdr b) 1))))]
       [(trace) (range (cadr e))]
       [(+ - *) (arithmetic-range (car e) (range (cadr e)) (range (caddr e)))]
       [(if)
        (hull (bounds (caddr e) (refine facts (cadr e) #t))
              (bounds (cadddr e) (refine facts (cadr e) #f)))]
       [(let)
        (bounds (caddr e)
                (fold-left (lambda (fs b) (cons (cons (car b) (bounds (cadr b) fs)) fs))
                           facts (cadr e)))]
       [else #f])]))

;; Three outcomes keep a proved false distinct from an unknown test.
(define (prove op a b)
  (cond [(not (and a b)) 'unknown]
        [(eq? op '<)
         (cond [(< (cdr a) (car b)) #t] [(>= (car a) (cdr b)) #f] [else 'unknown])]
        [(or (< (cdr a) (car b)) (< (cdr b) (car a))) #f]
        [(= (car a) (cdr a) (car b) (cdr b)) #t]
        [else 'unknown]))

(define (refine facts test truth)
  (define (narrow fs var limit lower?)
    (let ([old (bounds var fs)])
      (if (and (symbol? var) old)
          (let ([lo (if lower? (max limit (car old)) (car old))]
                [hi (if lower? (cdr old) (min limit (cdr old)))])
            (if (<= lo hi) (cons (cons var (cons lo hi)) fs) fs))
          fs)))
  (if (and (pair? test) (memq (car test) '(< =)))
      (let* ([x (cadr test)] [y (caddr test)] [a (bounds x facts)] [b (bounds y facts)])
        (cond [(not (and a b)) facts]
              [(eq? (car test) '<)
               (if truth
                   (narrow (narrow facts x (- (cdr b) 1) #f) y (+ (car a) 1) #t)
                   (narrow (narrow facts x (car b) #t) y (cdr a) #f))]
              [truth
               (let ([lo (max (car a) (car b))] [hi (min (cdr a) (cdr b))])
                 (fold-left (lambda (fs v) (narrow (narrow fs v lo #t) v hi #f))
                            facts (list x y)))]
              [else facts]))
      facts))

;; An interval with one member is already a constant. Returning it cannot
;; discard a draw or a trace because those were bound by emit beforehand.
(define (abstract-result code facts)
  (case (car code)
    [(< =) (prove (car code) (bounds (cadr code) facts) (bounds (caddr code) facts))]
    [(+ - *)
     (let ([r (bounds code facts)])
       (if (and r (= (car r) (cdr r))) (car r) 'unknown))]
    [else 'unknown]))
