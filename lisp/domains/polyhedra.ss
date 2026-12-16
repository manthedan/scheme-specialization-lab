;; Convex polyhedra represented by affine inequalities p <= 0. All symbols
;; here denote integers. Prove impossibility over the rational relaxation
;; with exact Fourier-Motzkin elimination. Budget exhaustion loses proofs.
(define (linear-coeff p x)
  (cond [(assoc (list x) p) => cdr] [else 0]))
(define (merge-rows a b)
  (fold-left (lambda (xs row) (if (member row xs) xs (cons row xs))) a b))
(define (infeasible? rows)
  (let loop ([rs rows] [fuel 12])
    (cond
      [(or (zero? fuel) (> (length rs) 96)) #f]
      [(exists (lambda (p) (let ([c (p-number p)]) (and c (> c 0)))) rs) #t]
      [else
       (let ([row (find (lambda (p) (not (p-number p))) rs)])
         (and row
           (let* ([x (car (car (find (lambda (t) (pair? (car t))) row)))]
                  [c (lambda (p) (linear-coeff p x))]
                  [pos (filter (lambda (p) (> (c p) 0)) rs)]
                  [neg (filter (lambda (p) (< (c p) 0)) rs)]
                  [rest (filter (lambda (p) (zero? (c p))) rs)])
             (and (<= (* (length pos) (length neg)) 128)
                  (loop
                    (fold-left
                      (lambda (out p)
                        (merge-rows out
                          (map (lambda (n) (p- (pscale (c p) n) (pscale (c n) p))) neg)))
                      rest pos)
                    (- fuel 1))))))])))
(define (path-rows env)
  (cond [(assq #f env) => (lambda (b) (component (cdr b) 'constraints))] [else '()]))
(define (relation args)
  (let ([a (component (car args) 'polyhedra)] [b (component (cadr args) 'polyhedra)])
    (and a b (cons (p- (car a) (car b)) (merge-rows (cdr a) (cdr b))))))
(define (poly-assume env test truth args)
  (let ([rel (and (pair? args) (relation args))])
    (if (not rel) env
        (let* ([p (car rel)] [op (car test)]
               [extra (cond [(eq? op '<) (list (if truth (p+ p (pconst 1)) (pscale -1 p)))]
                            [truth (list p (pscale -1 p))]
                            [else '()])]
               [rs (merge-rows (path-rows env) (append extra (cdr rel)))])
          (if (> (length rs) 96) env (cons (list #f (cons 'constraints rs)) env))))))
(define (polyhedral-transfer op args data env)
  (case op
    [(literal) (and (int-literal? data) (list (pconst data)))]
    [(integer random)
     (let* ([x (pvar (car data))] [lo (if (eq? op 'random) 0 (cadr data))]
            [hi (if (eq? op 'random) (cadr data) (caddr data))])
       (cons x (cons (p- (pconst lo) x) (if hi (list (p- x (pconst hi))) '()))))]
    [(+ - *)
     (let ([a (component (car args) 'polyhedra)] [b (component (cadr args) 'polyhedra)])
       (and a b
            (or (not (eq? op '*)) (p-number (car a)) (p-number (car b)))
            (cons ((case op [(+) p+] [(-) p-] [(*) p*]) (car a) (car b))
                  (merge-rows (cdr a) (cdr b)))))]
    [(< =)
     (let ([rel (relation args)])
       (and rel
            (let* ([p (car rel)] [neg (pscale -1 p)] [rs (merge-rows (path-rows env) (cdr rel))]
                   [impossible (lambda (q) (infeasible? (cons q rs)))])
              (if (eq? op '<)
                  (cond [(impossible neg) (make-proof #t)]
                        [(impossible (p+ p (pconst 1))) (make-proof #f)] [else #f])
                  (cond [(infeasible? (cons p (cons neg rs))) (make-proof #f)]
                        [(and (impossible (p+ p (pconst 1))) (impossible (p+ neg (pconst 1))))
                         (make-proof #t)] [else #f])))))]
    [else #f]))
(define polyhedra-domain
  (make-domain 'polyhedra polyhedral-transfer same-fact same-fact poly-assume))
