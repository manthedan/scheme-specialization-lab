;; Specialize the pure finite part of a call to colour-search. Evaluate
;; only this little expression grammar, never arbitrary input as Chez.
(define (colour-call? source)
  (and (list? source) (= 3 (length source)) (eq? 'define (car source))
       (pair? (caddr source)) (eq? 'colour-search (caaddr source))))
(define (colour-source size k rule)
  `(define (solve board) (colour-search ,size ,k ,rule board)))
(define (colour-graph source)
  (define (bad x) (rec-reject "expected a pure finite colouring problem" x))
  (define (unique? names)
    (and (for-all (lambda (x) (and (binder? x) (not (memq x '(and or not quotient modulo))))) names)
         (= (length names) (length (union names)))))
  (define (build e scope)
    (define (sub x) (build x scope))
    (cond
      [(or (fixnum? e) (boolean? e)) (lambda (env) e)]
      [(symbol? e) (unless (memq e scope) (bad e)) (lambda (env) (lookup e env))]
      [(not (and (list? e) (pair? e))) (bad e)]
      [(eq? (car e) 'let)
       (unless (and (= (length e) 3) (list? (cadr e))
                    (for-all (lambda (b) (and (list? b) (= (length b) 2))) (cadr e))) (bad e))
       (let* ([names (map car (cadr e))] [values (map (lambda (b) (sub (cadr b))) (cadr e))]
              [body (build (caddr e) (append names scope))])
         (unless (unique? names) (bad names))
         (lambda (env) (body (append (map (lambda (x f) (cons x (f env))) names values) env))))]
      [(memq (car e) '(and or))
       (let ([parts (map sub (cdr e))] [all? (eq? (car e) 'and)])
         (lambda (env) ((if all? for-all exists)
                        (lambda (f) (let ([r (f env)]) (unless (boolean? r) (bad e)) r)) parts)))]
      [(and (= 2 (length e)) (eq? 'not (car e)))
       (let ([f (sub (cadr e))]) (lambda (env) (not (f env))))]
      [(= 3 (length e))
       (let ([f (case (car e) [(=) =] [(<) <] [(+) +] [(-) -] [(*) *]
                    [(quotient) quotient] [(modulo) modulo] [else (bad e)])]
             [a (sub (cadr e))] [b (sub (caddr e))])
         (lambda (env) (f (a env) (b env))))]
      [else (bad e)]))
  (unless (and (colour-call? source) (list? (cadr source)) (= 2 (length (cadr source)))
               (unique? (cadr source)) (not (memq 'colour-search (cadr source)))
               (list? (caddr source)) (= 5 (length (caddr source)))
               (eq? (cadadr source) (list-ref (caddr source) 4))) (bad source))
  (let* ([call (caddr source)] [n (cadr call)] [k (caddr call)] [rule (cadddr call)])
    (unless (and (fixnum? n) (<= 1 n 256) (fixnum? k) (<= 2 k 16)
                 (list? rule) (= 3 (length rule)) (eq? 'lambda (car rule))
                 (list? (cadr rule)) (= 2 (length (cadr rule))) (unique? (cadr rule))) (bad call))
    (let* ([f (build (caddr rule) (cadr rule))] [ix (iota n)]
           [g (list->vector
                (map (lambda (i)
                       (mask-of (lambda (j)
                                  (and (not (= i j))
                                       (let ([v (guard (ex [else (bad rule)])
                                                  (f (map cons (cadr rule) (list i j))))])
                                         (unless (boolean? v) (bad rule)) v))) ix)) ix))])
      (for-each (lambda (i)
                  (for-each (lambda (j)
                              (unless (eq? (bitwise-bit-set? (vector-ref g i) j)
                                           (bitwise-bit-set? (vector-ref g j) i)) (bad rule))) ix)) ix)
      g)))

(define (colour-members mask)
  (let loop ([m mask] [out '()])
    (if (= m 0) (reverse out)
        (loop (bitwise-and m (- m 1)) (cons (bitwise-first-bit-set m) out)))))

;; A k-clique coloured with k values must receive every colour once.
;; Missing cliques only cost propagation. Every edge stays a hard ban.
(define (colour-cliques graph k)
  (define fuel 150000)
  (define groups '())
  (define slots 1024)
  (define (visit chosen available needed)
    (cond [(zero? needed) (set! slots (- slots 1)) (set! groups (cons chosen groups))]
          [else
           (let loop ([xs available])
             (when (and (> fuel 0) (>= (bitwise-bit-count xs) needed) (positive? slots))
               (let ([i (bitwise-first-bit-set xs)] [rest (bitwise-and xs (- xs 1))])
                 (set! fuel (- fuel 1))
                 (visit (bitwise-ior chosen (singleton i)) (bitwise-and rest (vector-ref graph i)) (- needed 1))
                 (loop rest))))]))
  (visit 0 (- (singleton (vector-length graph)) 1) k)
  (reverse groups))

;; Rows are assignments i <- d. Columns are obligations. Each row
;; also has a mask of incompatible rows, including its own cell.
(define-record-type cover (fields n k groups columns bans covers))
(define (derive-cover graph k groups)
  (define n (vector-length graph))
  (define size (* n k))
  (define (row i d) (+ (* k i) d))
  (define (colour-mask cells d)
    (fold-left (lambda (m i) (bitwise-ior m (singleton (row i d)))) 0 (colour-members cells)))
  (define columns
    (list->vector
      (append (map (lambda (i) (bitwise-arithmetic-shift-left (- (singleton k) 1) (* i k))) (iota n))
              (apply append (map (lambda (group) (map (lambda (d) (colour-mask group d)) (iota k))) groups)))))
  (define bans
    (list->vector
      (map (lambda (r) (let ([i (quotient r k)])
                         (bitwise-ior (vector-ref columns i)
                                      (colour-mask (vector-ref graph i) (modulo r k))))) (iota size))))
  (define covers (make-vector size 0))
  (vector-for-each
    (lambda (col j)
      (for-each (lambda (r) (vector-set! covers r (bitwise-ior (vector-ref covers r) (singleton j))))
                (colour-members col)))
    columns (list->vector (iota (vector-length columns))))
  (make-cover n k groups columns bans covers))

(define (verified-cover? source c)
  (guard (ex [else #f])
    (let* ([graph (colour-graph source)] [n (vector-length graph)] [k (caddr (caddr source))]
           [groups (cover-groups c)] [by-index (list->vector groups)]
           [cols (cover-columns c)] [rids (iota (* n k))]
           [ix (iota n)] [js (iota (vector-length cols))])
      (define (in-column? r col)
        (let ([i (quotient r k)] [d (modulo r k)])
          (if (< col n) (= col i)
              (and (= d (modulo (- col n) k))
                   (bitwise-bit-set? (vector-ref by-index (quotient (- col n) k)) i)))))
      (and (eqv? n (cover-n c)) (eqv? k (cover-k c)) (= (length js) (+ n (* k (length groups))))
           (= (* n k) (vector-length (cover-bans c)) (vector-length (cover-covers c)))
           (for-all (lambda (g)
                      (and (in-mask? g n) (= (bitwise-bit-count g) k)
                           (for-all (lambda (i)
                                      (included-mask? g (bitwise-ior (singleton i) (vector-ref graph i))))
                                    (colour-members g)))) groups)
           (for-all (lambda (col)
                      (and (in-mask? (vector-ref cols col) (* n k))
                           (= (vector-ref cols col) (mask-of (lambda (r) (in-column? r col)) rids)))) js)
           (for-all (lambda (r)
                      (let ([i (quotient r k)] [d (modulo r k)])
                        (and (in-mask? (vector-ref (cover-covers c) r) (length js))
                             (in-mask? (vector-ref (cover-bans c) r) (* n k))
                             (= (vector-ref (cover-covers c) r) (mask-of (lambda (j) (in-column? r j)) js))
                             (= (vector-ref (cover-bans c) r)
                                (mask-of (lambda (s)
                                           (let ([j (quotient s k)])
                                             (or (= i j) (and (= d (modulo s k))
                                                               (bitwise-bit-set? (vector-ref graph i) j)))))
                                         rids))))) rids)))))
