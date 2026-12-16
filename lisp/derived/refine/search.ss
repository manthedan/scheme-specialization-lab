;; Each collision yields a clause: keep at least one coordinate on
;; which the histories differ. Pack the clauses column-wise. A cost
;; W + 2^j encodes cardinality first and the feature mask second.
(define rf-kernel (read-one "lisp/derived/refine/choose.scm"))
(define rf-raw (struct-original (struct-definitions rf-kernel 1)))
(define (rf-execute code input) (guest-result (guest-call code input)))
(define rf-chooser (make-parameter (lambda (input) (rf-execute rf-raw input))))
(define (rf-columns features clauses)
  (let ([unit (expt 2 (length features))])
    (cons (sub1 (expt 2 (length clauses)))
      (apply append
        (map (lambda (f j)
               (list (+ unit (expt 2 j))
                     (fold-right (lambda (c acc) (+ (* 2 acc) (if (memv f c) 0 1))) 0 clauses)))
             features (iota (length features)))))))
(define (rf-minimum features clauses)
  (if (null? clauses) '()
      (let* ([cost ((rf-chooser) (rf-columns features clauses))]
             [unit (expt 2 (length features))]
             [chosen (rf-pick features
                       (filter (lambda (i) (bitwise-bit-set? cost i)) (iota (length features))))])
        (derive-require (and (= (quotient cost unit) (length chosen))
                             (for-all (lambda (c) (exists (lambda (i) (memv i c)) chosen)) clauses))
                        "invalid separating set")
        chosen)))
(define (rf-collision runs key guard)
  (exists
    (lambda (run)
      (let ([table (make-hashtable equal-hash equal?)])
        (exists
          (lambda (r)
            (let* ([args (car r)] [k (rf-pick args key)] [prior (hashtable-ref table k #f)])
              (cond [(not prior) (hashtable-set! table k r) #f]
                    [(if guard (equal? (rf-pick (car prior) guard) (rf-pick args guard))
                         (equal? (cadr prior) (cadr r))) #f]
                    [else (list (car run) prior r)])))
          (cdr run)))) runs))
(define (rf-refine runs features)
  (let loop ([clauses '()] [trace '()])
    (let* ([key (rf-minimum features clauses)] [answer (rf-collision runs key #f)]
           ;; Equal answers can still destroy reuse if distinct live
           ;; calls evict each other. Refine on these aliases as well.
           [w (or answer (rf-collision runs key features))])
      (if (not w) (list (list 'key key) (list 'refutations (reverse trace)))
          (let ([delta (filter (lambda (i) (not (= (list-ref (caadr w) i) (list-ref (caaddr w) i))))
                               features)])
            (derive-require (and (pair? delta) (< (length clauses) 128)) "no separator in budget")
            (loop (cons delta clauses) (cons (list key w delta (if answer 'answer 'alias)) trace)))))))
(define (rf-sites eqs sites deps traces)
  (define (procedure id)
    (define (mine? v) (= id (vector-ref v 0)))
    (define repeated
      (apply append (map (lambda (t) (filter (lambda (v) (and (mine? v) (pair? (cdr (vector-ref v 3)))))
                                             (cadr t))) traces)))
    ;; A boundary is a call site reaching a join of two executed paths.
    ;; Calls on a single-use spine don't have to materialize a table row.
    (define cuts (list-sort < (apply union (map (lambda (v) (vector-ref v 3)) repeated))))
    (define (common-literal? i)
      (let ([args (map (lambda (site) (list-ref (caddr (assv site sites)) i)) cuts)])
        (and (exact-real? (car args)) (for-all (lambda (a) (equal? (car args) a)) (cdr args)))))
    (and (pair? cuts)
      (let* ([relevant (list-ref deps id)]
             [fixed (filter common-literal? relevant)]
             [features (remp (lambda (j) (memv j fixed)) relevant)]
             [runs
              (map (lambda (t i)
                     (cons i (map (lambda (v) (list (vector-ref v 1) (vector-ref v 2)))
                                  (filter (lambda (v)
                                            (and (mine? v) (exists (lambda (s) (memv s cuts))
                                                                    (vector-ref v 3)))) (cadr t)))))
                   traces (iota (length traces)))])
        (append (list (list 'function id) (list 'sites cuts) (list 'repeated (length repeated))
                      (list 'constant fixed) (list 'guard features))
                (rf-refine runs features)))))
  (filter values (map procedure (iota (length eqs)))))
