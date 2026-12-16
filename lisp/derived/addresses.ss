;; Synthesize point accesses to a finite map whose occupied addresses
;; are exactly [l,u). Enumerate a*l+b*u+c and independent changes to
;; both bounds. A point edit must preserve every other cell in place.
(define addr-coefficients '(-1 0 1))
(define addr-candidates
  (let enumerate ([depth 5])
    (if (zero? depth) '(())
        (let ([rest (enumerate (sub1 depth))])
          (apply append (map (lambda (x) (map (lambda (t) (cons x t)) rest))
                             addr-coefficients))))))
(define (addr-check effect a b c dl du)
  ;; Translate l to zero and write n = u-l. After checking translation
  ;; invariance, every inequality is affine in n. A lower bound holds
  ;; for all n >= n0 if it holds at n0 and has nonnegative slope.
  (define n0 (if (positive? effect) 0 1))
  (define (nonnegative slope offset)
    (and (>= slope 0) (>= (+ (* slope n0) offset) 0)))
  (define (inside? left right)
    (and (nonnegative b (- c left))
         (nonnegative (- 1 b) (- right c 1))))
  (define (outside? left right)
    (or (nonnegative (- b) (- left c 1))
        (nonnegative (- b 1) (- c right))))
  (and (= (+ a b) 1) (= (- du dl) effect)
       (case effect
         [(0) (and (= dl du 0) (inside? 0 0))]
         [(1) (and (<= dl 0 du) (inside? dl du) (outside? 0 0))]
         [(-1) (and (<= du 0 dl) (inside? 0 0) (outside? dl du))])
       ;; The larger interval at n0 is a singleton. Each extra slot
       ;; lies after the probe if its slope is zero, before it otherwise.
       (list (if (zero? b) '< '>) (if (zero? b) 'l 'u) c dl du)))
(define (addr-actions effect)
  (filter values (map (lambda (e) (apply addr-check effect e)) addr-candidates)))
(define (addr-reverse cmp) (case cmp [(<) '>] [(>) '<] [else '=]))
(define (addr-oriented mask op)
  (if (eq? (car op) '<) mask (map addr-reverse mask)))
(define (addr-orders)
  ;; All nonempty subsets of strict comparisons. Both coordinates
  ;; must be distinct, since equal scores are coalesced on arrival.
  '((<) (>) (< >)))
(define (addr-filter? test mask op)
  ;; If this probe fails, could SOME other cell still match?
  (for-all (lambda (v)
             (apply (lambda (x y k)
                      (or (not (memq (rel-of x y) (addr-oriented mask op)))
                          (not (rel-run test y k)) (rel-run test x k))) v))
           rel-triples))
(define (addr-best? select mask op)
  (for-all (lambda (v)
             (let ([x (car v)] [y (cadr v)])
               (or (not (memq (rel-of x y) (addr-oriented mask op)))
                   (= x (rel-run select x y)))))
           rel-triples))
(define (addr-place? times scores survivors op)
  (and (memq '> (addr-oriented times op))
       (for-all (lambda (r) (memq (addr-reverse r) (addr-oriented scores op))) survivors)))

;; Universal substitution is the criterion for discarding a record.
;; In an expiring fold a newer item outlives an older one under every
;; cutoff. When seeking shortest hits, any future hit by the older
;; start must also be a hit by the newer, strictly closer start.
(define (addr-dominance select hit)
  (filter
    (lambda (r)
      (for-all
        (lambda (v)
          (apply (lambda (old new q)
                   (or (not (eq? (rel-of old new) r))
                       (if select
                           (and (= (rel-run select old new) new)
                                (= (rel-run select (rel-run select old q) new)
                                   (rel-run select new q)))
                           (or (not (rel-run hit old q)) (rel-run hit new q))))) v))
        rel-triples))
    rel-cases))
(define (addr-predicate mask)
  ;; Derive the actual guard from the proved order classes.
  (let ([expr (find (lambda (test)
                      (for-all (lambda (v)
                                 (let ([x (car v)] [y (cadr v)])
                                   (eq? (rel-run test x y)
                                        (and (memq (rel-of x y) mask) #t)))) rel-triples))
                    '((< z arg) (< arg z) (= z arg) (if (< z arg) #f #t) (if (< arg z) #f #t)))])
    (derive-require expr "no simple dominance guard")
    expr))

;; Each phase gives the solver an extensional obligation, never an
;; address. The same search implements both timeouts and first hits.
(define (addr-solve select hit . restriction)
  (define (enabled? key) (not (memq key restriction)))
  (define dominated (addr-dominance select hit))
  (define survivors (remp (lambda (r) (memq r dominated)) rel-cases))
  (define remove-test (addr-predicate dominated))
  (define rule-sets
    (if (enabled? 'single-probe) '((< >)) '((<) (>))))
  (define (attempt times scores probes)
    (define (choose effect pred)
      (find (lambda (a) (and (memq (car a) probes) (pred a))) (addr-actions effect)))
    (let ([retire (choose -1 (lambda (a) (addr-filter? hit (if select times scores) a)))]
          [reduce (choose -1 (lambda (a) (addr-filter? remove-test scores a)))]
          [store (choose 1 (lambda (a) (addr-place? times scores survivors a)))]
          [read (and select (choose 0 (lambda (a) (addr-best? select scores a))))])
      (and retire reduce store (or (not select) read)
           (list (list 'time times) (list 'score scores) (list 'retire retire)
                 (list 'reduce reduce) (list 'store store) (list 'read read)))))
  (define (masks key) (if (enabled? key) (addr-orders) '((< >))))
  (derive-require (and (memq '= dominated) (= 1 (length survivors))) "no strict surviving order")
  (let ([solutions
         (filter values
           (apply append
             (map (lambda (t)
                    (apply append
                      (map (lambda (s) (map (lambda (p) (attempt t s p)) rule-sets))
                           (masks 'forget-score))))
                  (masks 'forget-time))))])
    (list (list 'dominated dominated) (list 'remove-test remove-test)
          (list 'retire-test hit) (list 'layouts solutions))))
