;; Replace a running fixed point without redoing old rounds. The old
;; loop belongs to the original unspecialized guest analyzer. The continuation
;; can include arbitrary callers. No pending caller is replayed.
(define-record-type migration (fields round known pending domain))
(define on-meta-switch (make-parameter #f))
(define (grouped-program g)
  (let* ([classes (grouping-classes g)]
         [table (list 'dispatch (cons 'expand (map cons (iota (length classes)) classes)))]
         [decoder (unary-program (auto-compile-transfer table))])
    `(lambda (known)
       (lambda (pending)
         (,decoder (cons 'expand (,(worklist-source (grouping-rows g)) known pending)))))))

;; Find the existing loop once in the guest source. At runtime use
;; syntax identity and closure identity, so nested invocations have
;; separate histories. Only the first eligible loop is migrated.
(define (find-fixpoint t)
  (and (pair? t) (not (eq? (car t) 'quote))
       (if (and (eq? (car t) 'fun) (eq? (cadr t) 'close)) t
           (exists find-fixpoint (cdr t)))))
(define (live-analysis m block seed rounds budget)
  (define analyzer (core ai-block))
  (define loop-fn (find-fixpoint analyzer))
  (define entry (cadddr loop-fn))
  (define n (atoms m))
  (define histories (make-weak-eq-hashtable))
  (define switched #f)
  (define (hook s left charge)
    (if (or switched (not (eq? (car s) 'ev)) (not (eq? entry (cadr s)))) s
        (let* ([env (caddr s)] [self (lookup (cadr loop-fn) env)] [known (lookup (caddr loop-fn) env)]
               [prior (hashtable-ref histories self '(0 . 0))] [count (car prior)])
          (cond
            [(< count rounds)
             (hashtable-set! histories self (cons (+ count 1) known)) s]
            [(> count rounds) s]
            [else
             (hashtable-set! histories self (cons (+ count 1) known))
             (guard (ex [(discovery-miss? ex) s])
               (let ([p (improve m (list (lookup 'op env)) left)])
                 (and p
                      (let* ([pending (- known (cdr prior))] [live (list known pending)]
                             [g (discover-grouping (loop-proof-rows p) live)]
                             [pack (lambda (value) (pack-classes (grouping-classes g) value))]
                             [next (ev (core (cons (grouped-program g) (map pack live))) '() (cadddr s))])
                        (charge (loop-proof-work p))
                        (set! switched (make-migration count known pending g))
                        (when (on-meta-switch) ((on-meta-switch) s next))
                        next))))]))))
  (unless (and (in-mask? seed n) (fixnum? rounds) (<= 0 rounds))
    (error 'live-analysis "invalid seed or round"))
  (let* ([run (list 'app analyzer (core (compiled-step m)))]
         [query (list 'app (list 'app run (list 'quote (check-block m block))) (list 'quote seed))]
         [answer (bounded-run (start-core query '()) budget hook)])
    (list answer switched)))
