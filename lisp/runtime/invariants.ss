;; An affine space is represented by a projection onto some coordinates
;; and a polynomial for each original coordinate in terms of these pivots.
;; The analyzer never receives a list, a continuation or an input sample.
(define-record-type live-space (fields pivots expressions))
(define-record-type live-proof (fields space moments))

(define (live-project space xs)
  (map (lambda (i) (list-ref xs i)) (live-space-pivots space)))

(define (live-eval p env)
  (fold-left
    (lambda (sum term)
      (+ sum (fold-left (lambda (v x) (* v (lookup x env))) (cdr term) (car term))))
    0 p))

(define (live-member? model space point)
  (let ([env (map cons (branch-model-vars model) point)])
    (for-all (lambda (expr x) (= (live-eval expr env) x))
             (live-space-expressions space) point)))

;; Row operations on directions through the concrete call. Maintaining
;; unit columns at the pivots makes projection a left inverse on the span.
(define (live-eliminate v row)
  (let ([factor (list-ref v (car row))])
    (map (lambda (x y) (- x (* factor y))) v (cdr row))))
(define (live-extend rows vector)
  (define residual (fold-left live-eliminate vector rows))
  (let find ([rest residual] [i 0])
    (cond [(null? rest) rows]
          [(zero? (car rest)) (find (cdr rest) (+ i 1))]
          [else
           (let ([new (cons i (map (lambda (x) (/ x (car rest))) residual))])
             (cons new (map (lambda (row) (cons (car row) (live-eliminate (cdr row) new))) rows)))])))

(define (live-span vars origin rows)
  (let* ([pivots (map car rows)]
         [deltas (map (lambda (i) (p- (pvar (list-ref vars i)) (pconst (list-ref origin i)))) pivots)])
    (make-live-space pivots
      (map (lambda (v i)
             (branch-limit
               (fold-left (lambda (p row delta) (p+ p (pscale (list-ref (cdr row) i) delta)))
                          (pconst v) rows deltas)))
           origin (iota (length vars))))))

(define (live-image model space path)
  (let ([env (cons (cons 'item (pvar 'item))
                   (map cons (branch-model-vars model) (live-space-expressions space)))])
    (map (lambda (p) (branch-subst p env)) path)))

;; Each monomial in an image has a vector of coefficients. Add all
;; those directions, including the constant displacement from the origin.
;; Keeping every action for every item overapproximates conditional guards.
(define (live-hull model origin)
  (define vars (branch-model-vars model))
  (define paths (apply append (branch-leaves (branch-model-tree model))))
  (define (extend space rows path)
    (let* ([diff (map p- (live-image model space path) (map pconst origin))]
           [keys (fold-left (lambda (ks t) (if (member (car t) ks) ks (cons (car t) ks)))
                            '() (apply append diff))])
      (fold-left
        (lambda (basis key)
          (live-extend basis (map (lambda (p) (cond [(assoc key p) => cdr] [else 0])) diff)))
        rows keys)))
  ;; Bound speculative analysis even if an interpreted prefix has
  ;; already produced a very large integer. The guest has no such cap.
  (for-each (lambda (v) (branch-limit (pconst v))) origin)
  (let loop ([rows '()])
    (let ([space (live-span vars origin rows)])
      (if (= (length rows) (length vars)) space
          (let ([more (fold-left (lambda (bs path) (extend space bs path)) rows paths)])
            (if (= (length more) (length rows)) space (loop more)))))))

;; Restrict the source transitions to the proposed coordinate system.
;; Each item test is unchanged. Only the state is represented differently.
(define (live-restrict model space point)
  (define vars (branch-model-vars model))
  (define (walk tree)
    (if (eq? (car tree) 'paths)
        (cons 'paths
          (map (lambda (args) (live-project space (live-image model space args))) (cdr tree)))
        (list 'if (cadr tree) (walk (caddr tree)) (walk (cadddr tree)))))
  (make-branch-model (branch-model-defs model) (live-project space (branch-model-names model))
    (live-project space vars) (live-project space point) 'sum
    (branch-subst (branch-model-goal model) (map cons vars (live-space-expressions space)))
    (walk (branch-model-tree model))))

;; Check induction by substitution, independently of the span search.
;; Also check the projected moment equations with the existing verifier.
(define (verified-live? model point proof)
  (guard (ex [else #f])
    (let* ([space (live-proof-space proof)] [vars (branch-model-vars model)]
           [pivots (live-space-pivots space)] [names (live-project space vars)]
           [formulas (live-space-expressions space)])
      (and (eq? (branch-model-mode model) 'sum)
           (for-all exact-real? point)
           (= (length vars) (length formulas) (length point))
           (= (length pivots) (length (union names)))
           (for-all (lambda (p)
                      (for-all (lambda (term)
                                 (and (exact-real? (cdr term))
                                      (or (null? (car term))
                                          (and (= (length (car term)) 1) (memq (caar term) names)))))
                               p))
                    formulas)
           (equal? (map pvar names) (live-project space formulas))
           (live-member? model space point)
           (for-all
             (lambda (args)
               (let* ([next (live-image model space args)]
                      [env (map cons names (live-project space next))])
                 (equal? next (map (lambda (p) (branch-subst p env)) formulas))))
             (apply append (branch-leaves (branch-model-tree model))))
           (verify-moments (live-restrict model space point) (live-proof-moments proof))))))

(define (live-prove model point space bound)
  (unless (and (eq? (branch-model-mode model) 'sum) (for-all exact-real? point))
    (branch-bad "expected an exact path sum" point))
  (let* ([local (live-restrict model space point)]
         [proof (make-live-proof space (derive-moments local bound))])
    (unless (verified-live? model point proof) (branch-bad "could not verify live certificate" point))
    proof))
