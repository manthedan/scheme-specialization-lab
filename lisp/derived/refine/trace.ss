;; The same deterministic stream for every source. Runs have separate
;; histories. Equal positions on different inputs are unrelated.
(define rf-inputs
  (apply append
    (map (lambda (n)
           (let ([xs (iota n)])
             (list (make-list n 0) (make-list n 1) xs (reverse xs)
                   (map (lambda (i) (modulo (+ 1 (* i 5)) 7)) xs)
                   (map (lambda (i) (- (modulo (* 11 i) 5) 2)) xs)
                   (map (lambda (i) (if (even? i) 3 1)) xs))))
         '(3 5 7 9 11))))
(define (rf-pick args mask) (map (lambda (j) (list-ref args j)) mask))
;; A node holds the procedure number, formals, answer, incoming call
;; sites and unfolded tree size. Record edges only on first expansion.
(define (rf-trace eqs deps input)
  (define data (list->vector input))
  (define budget 30000)
  (define table (make-hashtable equal-hash equal?))
  (define nodes '())
  (define size 0)
  (define (visit f site args)
    (define key (cons f (rf-pick args (list-ref deps f))))
    (define prev (hashtable-ref table key #f))
    (cond [prev
           (derive-require (vector-ref prev 4) "cyclic probe")
           (vector-set! prev 3 (cons site (vector-ref prev 3)))
           (set! size (+ size (vector-ref prev 4)))
           (vector-ref prev 2)]
          [else
           (let* ([d (list-ref eqs f)] [start size] [v (vector f args #f (list site) #f)])
             (hashtable-set! table key v)
             (set! nodes (cons v nodes))
             (set! size (add1 size))
             (let ([result (walk (caddr d) (map cons (cadr d) args))])
               (vector-set! v 2 result) (vector-set! v 4 (- size start)) result))]))
  (define (walk t env)
    (define (sub x) (walk x env))
    (set! budget (sub1 budget))
    (derive-require (>= budget 0) "probe budget")
    (cond [(eq? t 'size) (vector-length data)]
          [(symbol? t) (cdr (assq t env))]
          [(not (pair? t)) t]
          [else
           (case (car t)
             [(if) (sub (if (sub (cadr t)) (caddr t) (cadddr t)))]
             [(bind) (walk (cadddr t) (cons (cons (cadr t) (sub (caddr t))) env))]
             [(array-ref)
              (let ([i (sub (caddr t))])
                (derive-require (<= 0 i (sub1 (vector-length data))) "probe outside input")
                (vector-ref data i))]
             [(call) (visit (caddr t) (cadr t) (map sub (cadddr t)))]
             [else
              (let ([vs (map sub (cdr t))])
                (when (memq (car t) '(bits-and bits-or))
                  (derive-require (for-all (lambda (v) (and (integer? v) (>= v 0))) vs) "non-bitset"))
                (let ([v (perform (car t) vs)])
                  (when (number? v)
                    (derive-require (< (+ (bitwise-length (numerator v))
                                          (bitwise-length (denominator v))) 4096) "scalar budget"))
                  v))])]))
  (visit (sub1 (length eqs)) -1 '(0))
  (list size (reverse nodes)))
(define (rf-run-probes eqs deps)
  (filter values (map (lambda (xs) (derive-try (lambda () (rf-trace eqs deps xs)))) rf-inputs)))
