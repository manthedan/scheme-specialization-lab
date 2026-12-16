(load "lisp/branches/partition.ss")

;; Slot (q . f) aggregates f(registers) over histories in control state q.
;; Pull each demanded observation back through every incoming edge. A row
;; is a list of (slot coefficient bias) terms, with coefficients in item.
(define (choice-incoming m q)
  (filter (lambda (edge) (= q (choice-edge-to edge))) (choice-model-edges m)))
(define (choice-pull m f edge)
  (branch-subst f (map cons (choice-model-vars m) (choice-edge-updates edge))))

(define (discover-transfer source)
  (define defs (struct-definitions source 1))
  (define m (choice-model-of defs))
  (define basis '())
  (define (slot q f)
    (let* ([key (cons q f)] [tail (member key basis)] [i (length basis)])
      (cond [tail (- i (length tail))]
            [(>= i 32) (branch-bad "open family of path observations" 'basis-limit)]
            [else (set! basis (append basis (list key))) i])))
  (define (express q p)
    (if (eq? '+ (choice-model-op m))
        ;; Sum of a polynomial is linear in its monomial moments. The
        ;; constant monomial counts paths, including repeated choices.
        (map (lambda (t)
               (let* ([xs (remq 'item (car t))] [power (- (length (car t)) (length xs))])
                 (list (slot q (poly-term xs 1))
                       (poly-term (make-list power 'item) (cdr t)) '()))) p)
        ;; Joint extrema. Split f(T(r,x)) = k*g(r) + b(x), k > 0.
        ;; Retain negative orientations as separate directions. A zero
        ;; direction can still distinguish an empty group of histories.
        (let-values ([(a b) (partition (lambda (t) (pair? (remq 'item (car t)))) p)])
          (when (exists (lambda (t) (memq 'item (car t))) a)
            (branch-bad "item-dependent direction" 'coefficient))
          (let ([k (if (null? a) 1 (abs (cdar a)))])
            (list (list (slot q (pscale (/ 1 k) a)) (pconst k) b))))))
  (define queries (map express (iota (length (choice-model-states m))) (choice-model-goals m)))
  (let close ([i 0] [rows '()])
    (if (= i (length basis))
        (let ([p (vector 'path-summary defs basis (reverse rows) queries)])
          (unless (verified-transfer? p) (error 'discover-transfer "bad transfer certificate"))
          p)
        (let* ([key (list-ref basis i)]
               [row (map (lambda (edge)
                           (express (choice-edge-from edge) (choice-pull m (cdr key) edge)))
                         (choice-incoming m (car key)))])
          (close (+ i 1) (cons row rows))))))

;; Reconstruct polynomial identities without using the search, its
;; normalization, or its choice of basis. Check every edge, including
;; multiplicity. The initial tuple and guards come from the source.
(define (verified-transfer? p)
  (guard (e [else #f])
    (let* ([m (choice-model-of (vector-ref p 1))] [basis (vector-ref p 2)]
           [sum? (eq? '+ (choice-model-op m))] [n (length (choice-model-states m))])
      (define (only? f vars)
        (for-all (lambda (t) (for-all (lambda (x) (memq x vars)) (car t))) f))
      (define (verify q target row terminal?)
        (and (or sum? (= 1 (length row)))
             (for-all
               (lambda (term)
                 (let ([key (list-ref basis (car term))] [k (cadr term)] [b (caddr term)]
                       [allowed (if terminal? '() '(item))])
                   (and (= 3 (length term)) (= q (car key)) (only? k allowed) (only? b allowed)
                        (if sum? (null? b) (and (p-number k) (positive? (p-number k))))))) row)
             (equal? target
               (fold-left (lambda (s term)
                            (let ([f (cdr (list-ref basis (car term)))])
                              (p+ s (p+ (branch-product f (cadr term)) (caddr term)))))
                          '() row))))
      (and (eq? (vector-ref p 0) 'path-summary) (= 5 (vector-length p))
           (= n (length (vector-ref p 4))) (= (length basis) (length (vector-ref p 3)))
           (for-all (lambda (key row)
                      (let ([edges (choice-incoming m (car key))])
                        (and (fixnum? (car key)) (<= 0 (car key)) (< (car key) n)
                             (only? (cdr key) (choice-model-vars m)) (= (length edges) (length row))
                             (for-all (lambda (edge terms)
                                        (verify (choice-edge-from edge)
                                                (choice-pull m (cdr key) edge) terms #f))
                                      edges row)))) basis (vector-ref p 3))
           (for-all (lambda (q goal terms) (verify q goal terms #t))
                    (iota n) (choice-model-goals m) (vector-ref p 4))))))

(define (transfer-report p)
  (let* ([m (choice-model-of (vector-ref p 1))] [vars (choice-model-vars m)]
         [names (map cons vars (cdadar (vector-ref p 1)))])
    (list (if (eq? '+ (choice-model-op m)) 'conditional-moments 'joint-extrema)
          (cons 'control (map (lambda (x) (lookup x names)) (choice-model-controls m)))
          (cons 'states (choice-model-states m))
          (cons (choice-model-op m)
                (map (lambda (key) (list (car key) (poly-code (cdr key) (lambda (x) (lookup x names)))))
                     (vector-ref p 2))))))

(define (transfer-program p)
  (unless (verified-transfer? p) (error 'transfer-program "invalid certificate"))
  (let* ([m (choice-model-of (vector-ref p 1))] [basis (vector-ref p 2)]
         [op (choice-model-op m)] [sum? (eq? op '+)] [empty (if sum? 0 #f)]
         [env (map cons (choice-model-vars m) (map pconst (choice-model-initial m)))])
    (define (initial key)
      (if (zero? (car key)) (p-number (branch-subst (cdr key) env)) empty))
    (define (term t)
      (let* ([s (slot-name (car t))]
             [x (term+ (term* (poly-code (cadr t) values) s) (poly-code (caddr t) values))])
        (if (or sum? (eq? x s)) x (list 'if s x #f))))
    ;; #f is bottom for extrema. In particular, a numerical zero is live.
    (define (merge a b)
      (cond [sum? (term+ a b)] [(not a) b] [(not b) a]
            [else `(let ((lhs ,a) (rhs ,b))
                     (if lhs (if rhs (,op lhs rhs) lhs) rhs))]))
    (define (combine expressions) (fold-right merge empty expressions))
    (define (row terms) (combine (map term terms)))
    (define (update key rows)
      (combine (map (lambda (edge terms)
                      (let ([test (choice-edge-guard edge)])
                        (if (eq? test #t) (row terms) (list 'if test (row terms) empty))))
                    (choice-incoming m (car key)) rows)))
    ;; Unpack each old slot once. Rewalking the tuple to index every
    ;; slot separately makes a wide, otherwise sparse update expensive.
    (define (bind-slots body)
      (let loop ([i 0])
        (if (= i (length basis)) body
            `(let ((,(slot-name i) (car state)) (state (cdr state))) ,(loop (+ i 1))))))
    (let* ([updates (map update basis (vector-ref p 3))]
           [output (combine (map row (vector-ref p 4)))]
           [step (bind-slots (fold-right (lambda (x rest) (list 'cons x rest)) ''() updates))])
      `(let ((push (lambda (item) (lambda (state) ,step))) (finish (lambda (state) ,(bind-slots output))))
         (lambda (input)
           ((rec loop (xs)
              (lambda (state)
                (if (null? xs) (finish state)
                    (if (whole? (car xs))
                        (loop (cdr xs) (push (car xs) state))
                        (,(structural-original p) input)))))
            input ',(map initial basis)))))))
