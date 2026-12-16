;; Over nonnegative numbers, a sum is positive if any summand is,
;; a product if all factors are. A term is a mask of variables required
;; on ONE path. A family of terms denotes their disjunction.
(define (included-mask? s t) (= s (bitwise-and s t)))
(define (support-add terms m)
  (cond [(exists (lambda (t) (included-mask? t m)) terms) terms]
        [(>= (length terms) 256) (branch-bad "support expansion budget exceeded" m)]
        [else (cons m (filter (lambda (t) (not (included-mask? m t))) terms))]))
(define (support-union xs ys) (fold-left support-add xs ys))
(define (support-times xs ys)
  (fold-left (lambda (out x)
               (fold-left (lambda (out y) (support-add out (bitwise-ior x y))) out ys))
             '() xs))
(define (support-vars model)
  (map cons (branch-model-vars model) (map singleton (iota (length (branch-model-vars model))))))
(define (support-terms p vars live?)
  (fold-left
    (lambda (terms t)
      (if (and (not live?) (memq 'item (car t))) terms
          (support-add terms
            (fold-left (lambda (m x) (if (eq? x 'item) m (bitwise-ior m (lookup x vars))))
                       0 (car t)))))
    '() p))
(define (support-pull m alternatives)
  (fold-left
    (lambda (out args)
      ;; Multiply inside a branch, then take the union of branches.
      (support-union out
        (fold-left (lambda (terms xs i)
                     (if (bitwise-bit-set? m i) (support-times terms xs) terms))
                   '(0) args (iota (length args)))))
    '() alternatives))
(define (mask-of predicate xs)
  (fold-left (lambda (m x i) (if (predicate x) (bitwise-ior m (singleton i)) m))
             0 xs (iota (length xs))))
(define (support-label i) (string->symbol (format "op~a" i)))
(define (support-actions model)
  ;; The first action in each pair stands for zero, the second for
  ;; positive items. Identical actions will share one compiled row set.
  (apply append
    (map (lambda (paths) (list (cons #f paths) (cons #t paths)))
         (branch-leaves (branch-model-tree model)))))
(define-record-type supports (fields basis initial machine labels groups))
(define (derive-support model bound)
  (define vars (support-vars model))
  (define groups (branch-groups model))
  (define (canonical terms)
    (list-sort < (fold-left (lambda (out x) (support-add out (orbit-representative groups x)))
                            '() terms)))
  (define goal (canonical (support-terms (branch-model-goal model) vars #t)))
  (define basis (list-sort < goal))
  (define actions
    (map (lambda (act)
           (map (lambda (args)
                  (map (lambda (p) (support-terms p vars (car act))) args)) (cdr act)))
         (support-actions model)))
  (define (index xs) (mask-of (lambda (x) (memv x xs)) basis))
  (define (emit formulas)
    (let ([seen '()] [ops '()])
      (define (intern! deps)
        (cond [(assoc deps seen) => cdr]
              [else
               (let* ([label (support-label (length seen))]
                      [rows (map (lambda (x i)
                                   (cons i (mask-of (lambda (terms) (memv x terms)) deps)))
                                 basis (iota (length basis)))])
                 (set! seen (cons (cons deps label) seen))
                 (set! ops (cons (cons label rows) ops))
                 label)]))
      (let* ([n (length actions)]
             [labels (reverse (fold-left
                                (lambda (out i)
                                  (cons (intern! (map (lambda (row) (list-ref row i)) formulas)) out))
                                '() (iota n)))]
             [on (orbit-representative groups (mask-of positive? (branch-model-initial model)))])
        (make-supports basis (mask-of (lambda (x) (included-mask? x on)) basis)
                       (cons (index goal) (reverse ops)) labels groups))))
  (let close ([i 0] [out '()])
    (when (> (length basis) bound) (branch-bad "correlation basis limit" bound))
    (if (= i (length basis)) (emit (reverse out))
        (let* ([m (list-ref basis i)]
               [ts (map (lambda (paths) (canonical (support-pull m paths))) actions)])
          (for-each (lambda (x) (unless (memv x basis) (set! basis (append basis (list x)))))
                    (apply append ts))
          (close (+ i 1) (cons ts out))))))

;; Independent check. Expand ordinary arithmetic products after
;; substitution, then compare positive DNFs by mutual implication.
;; This neither runs the worklist nor enumerates truth assignments.
(define (verify-support model result)
  (parameterize ([branch-degree 96]) (check-support-products model result)))
(define (check-support-products model result)
  (guard (ex [else #f])
    (let* ([bs (supports-basis result)] [m (check-machine (supports-machine result))]
           [vars (branch-model-vars model)] [actions (support-actions model)]
           [labels (supports-labels result)] [indices (iota (length bs))]
           [groups (supports-groups result)] [bits (support-vars model)]
           [on (orbit-representative groups (mask-of positive? (branch-model-initial model)))]
           [initial (map (lambda (v i) (cons v (pconst (if (bitwise-bit-set? on i) 1 0))))
                         vars (iota (length vars)))])
      (define (monomial mask)
        (poly-term (list-sort indeterminate<?
                     (filter (lambda (v) (possible? mask (lookup v bits))) vars)) 1))
      (define (meaning bits)
        (fold-left (lambda (p i) (if (bitwise-bit-set? bits i) (p+ p (monomial (list-ref bs i))) p))
                   '() indices))
      ;; A term implies another up to permutation when it needs
      ;; at least as many distinct positive members of every group
      ;; and contains every individually required variable.
      (define grouped (map (lambda (g) (map (lambda (i) (list-ref vars i)) g)) groups))
      (define single (remp (lambda (x) (memq x (apply append grouped))) vars))
      (define (count-in g term) (length (filter (lambda (x) (memq x term)) g)))
      (define (covers t u)
        (and (for-all (lambda (x) (or (not (memq x u)) (memq x t))) single)
             (for-all (lambda (g) (>= (count-in g t) (count-in g u))) grouped)))
      (define (implies p q)
        (for-all (lambda (t) (exists (lambda (u) (covers (car t) (car u))) q)) p))
      (define (same p q) (and (implies p q) (implies q p)))
      (and (eq? (branch-model-mode model) 'may) (valid-groups? model groups)
           (= (length bs) (atoms m)) (= (length labels) (length actions))
           (for-all (lambda (mask) (in-mask? mask (length vars))) bs)
           (same (branch-model-goal model) (meaning (car m)))
           (= (supports-initial result)
              (mask-of (lambda (x) (positive? (p-number (branch-subst (monomial x) initial)))) bs))
           (for-all
             (lambda (act name)
               (let* ([rows (cdr (assq name (cdr m)))]
                      [maps (map (lambda (args)
                                   (map cons vars
                                     (map (lambda (p) (branch-subst p
                                            (cons (cons 'item (pconst (if (car act) 1 0)))
                                                  (map cons vars (map pvar vars))))) args)))
                                 (cdr act))])
                 (for-all
                   (lambda (x i)
                     (let ([pre (fold-left (lambda (out env)
                                             (p+ out (branch-subst (monomial x) env))) '() maps)]
                           [edges (mask-of (lambda (row) (bitwise-bit-set? (cdr row) i)) rows)])
                       (same pre (meaning edges)))) bs indices)))
             actions labels)))))

;; Recreate the source decision tree, selecting the transfer for a
;; zero or positive item at each leaf. No state-specific branching.
(define (support-select model result . handler)
  (define (render op) (if (null? handler) (list 'quote op) ((car handler) op)))
  (define (branch test a b)
    (define (same-test? t) (and (pair? t) (eq? (car t) 'if) (equal? (cadr t) test)))
    (let ([yes (if (same-test? a) (caddr a) a)] [no (if (same-test? b) (cadddr b) b)])
      (if (equal? yes no) yes (list 'if test yes no))))
  (let walk ([tree (branch-model-tree model)] [ids (supports-labels result)])
    (if (eq? (car tree) 'paths)
        (branch '(= item 0) (render (car ids)) (render (cadr ids)))
        (let ([offset (* 2 (length (branch-leaves (caddr tree))))])
          (branch (cadr tree) (walk (caddr tree) ids) (walk (cadddr tree) (list-tail ids offset)))))))
