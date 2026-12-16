;; Backward predicate discovery. Start with the Boolean readout, then
;; ask which facts about the old tuple determine each fact after a push.
;; Reject an unsupported preimage instead of approximating a transition.
(define (input-cuts updates)
  (define cuts '())
  (define (walk e)
    (cond
      [(eq? e 'item) (rec-reject "finite discovery requires comparisons of item with literals" e)]
      [(pair? e)
       (if (and (memq (car e) '(< =)) (memq 'item (cdr e)))
           (let ([n (if (eq? 'item (cadr e)) (caddr e) (cadr e))])
             (unless (exact-real? n) (rec-reject "nonconstant input threshold" e))
             (unless (member n cuts) (set! cuts (cons n cuts))))
           (for-each walk (cdr e)))]))
  (for-each walk updates)
  (when (> (length cuts) 16) (rec-reject "too many input cuts" cuts))
  (list-sort < cuts))
;; One representative for every open interval and singleton. By the
;; grammar above, all update expressions are constant in item on a cell.
(define (cell-items cuts)
  (if (null? cuts) '(0)
      (cons (- (car cuts) 1)
            (let loop ([cs cuts])
              (let ([x (car cs)])
                (cons x (if (null? (cdr cs)) (list (+ x 1))
                            (cons (/ (+ x (cadr cs)) 2) (loop (cdr cs))))))))))
(define (specialize-cell updates item)
  (define (walk e)
    (cond
      [(eq? e 'item) item]
      [(not (pair? e)) e]
      [(eq? (car e) 'if)
       (let ([t (walk (cadr e))])
         (if (boolean? t) (walk (if t (caddr e) (cadddr e)))
             (list 'if t (walk (caddr e)) (walk (cadddr e)))))]
      [else
       (let ([args (map walk (cdr e))])
         (if (for-all exact-real? args) (perform (car e) args) (cons (car e) args)))]))
  (define (integer-form? e)
    (if (pair? e) (for-all integer-form? (cdr e)) (or (not (number? e)) (int-literal? e))))
  (let ([terms (map walk updates)])
    (unless (for-all integer-form? terms) (rec-reject "expected integer counter updates" terms))
    terms))

;; Inductive sign invariant. Start with every nonnegative initial integer.
;; Drop a candidate when its update can leave the set in any input cell.
(define (inductive-nonnegative initial cells)
  (let loop ([names (map car (filter (lambda (b) (and (int-literal? (cdr b)) (>= (cdr b) 0))) initial))])
    (define (positive-or-zero? t)
      (cond [(symbol? t) (memq t names)] [(number? t) (>= t 0)]
            [(not (pair? t)) #f]
            [else (case (car t)
                    [(if) (for-all positive-or-zero? (cddr t))]
                    [(+ * min) (for-all positive-or-zero? (cdr t))]
                    [(max) (exists positive-or-zero? (cdr t))]
                    [else #f])]))
    (let ([keep (filter (lambda (s) (for-all (lambda (c) (positive-or-zero? (lookup s c))) cells)) names)])
      (if (equal? keep names) keep (loop keep)))))

;; A Boolean formula contains constants, integer indices of old bits, and
;; if nodes. All requested predicates must close under every input cell.
(define (predicate-closure plan items)
  (define slots (summary-slots plan))
  (define initial (map cons slots (summary-empty plan)))
  (define cells (map (lambda (x) (map cons slots (specialize-cell (summary-updates plan) x))) items))
  (define nonnegative (inductive-nonnegative initial cells))
  (define predicates '())
  (define ids '())
  (define fuel 50000)
  (define (request fact)
    (cond [(assoc fact ids) => cdr]
          [else (let ([i (length predicates)])
                  (when (>= i 64) (rec-reject "predicate closure exceeded 64 facts" fact))
                  (set! predicates (append predicates (list fact)))
                  (set! ids (cons (cons fact i) ids))
                  i)]))
  (define (ite c a b)
    (set! fuel (- fuel 1))
    (when (negative? fuel) (rec-reject "predicate budget exhausted" (car predicates)))
    (cond [(boolean? c) (if c a b)] [(equal? a b) a] [(and (eq? a #t) (eq? b #f)) c]
          [else (list 'if c a b)]))
  (define (unsupported t) (rec-reject "cannot represent exact predicate preimage" t))
  (define (less t k)
    (cond
      [(int-literal? t) (< t k)]
      [(symbol? t)
       (if (and (<= k 0) (memq t nonnegative)) #f (request (list '< t k)))]
      [(not (pair? t)) (unsupported t)]
      [else
       (let ([a (cadr t)] [b (caddr t)])
         (case (car t)
           [(if) (ite (truth a) (less b k) (less (cadddr t) k))]
           [(max) (ite (less a k) (less b k) #f)]
           [(min) (ite (less a k) #t (less b k))]
           [(+) (cond [(int-literal? a) (less b (- k a))]
                      [(int-literal? b) (less a (- k b))] [else (unsupported t)])]
           [(-) (if (int-literal? b) (less a (+ k b)) (unsupported t))]
           [else (unsupported t)]))]))
  (define (truth t)
    (cond
      [(boolean? t) t] [(symbol? t) (request (list 'truth t))]
      [(not (pair? t)) (unsupported t)]
      [else
       (let ([a (cadr t)] [b (caddr t)])
         (case (car t)
           [(if) (ite (truth a) (truth b) (truth (cadddr t)))]
           [(<) (cond [(int-literal? b) (less a b)]
                      [(int-literal? a) (ite (less b (+ 1 a)) #f #t)] [else (unsupported t)])]
           [(=) (let ([k (if (int-literal? a) a b)] [e (if (int-literal? a) b a)])
                  (unless (int-literal? k) (unsupported t))
                  (ite (less e k) #f (less e (+ 1 k))))]
           [else (unsupported t)]))]))
  (define (pull pred env)
    (let ([rhs (lookup (cadr pred) env)])
      (if (eq? (car pred) 'truth) (truth rhs) (less rhs (caddr pred)))))
  (unless (and (boolean? (cdar initial))
               (for-all (lambda (x) (or (int-literal? x) (boolean? x))) (summary-empty plan)))
    (rec-reject "expected a Boolean query with Boolean or integer state" initial))
  (request '(truth s0))
  (let close ([i 0] [rows '()])
    (if (= i (length predicates))
        (list predicates (map (lambda (p) (pull p initial)) predicates) (reverse rows))
        (let* ([p (list-ref predicates i)]
               [rhs (let loop ([cs cells])
                      (if (null? cs) '()
                          (let ([x (pull p (car cs))]) (cons x (loop (cdr cs))))))])
          (close (+ 1 i) (cons rhs rows))))))
