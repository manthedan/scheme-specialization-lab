;; A product of independently selectable domains. Within a component #f
;; means top. At the product level () is top and 'bottom is unreachable.
;; A transfer may instead return a proved scalar, including boolean false.
(define-record-type domain (fields name transfer join widen assume))
(define-record-type proof (fields value))
(define-record-type projection (fields facts))
(define current-domains (make-parameter '()))
(define on-proof (make-parameter (lambda (domain op value) (void))))
(define on-iteration (make-parameter (lambda (name n) (void))))
(define (same-fact a b) (and (equal? a b) a))
(define (ignore-guard env test taken? args) env)
(define (simple-domain name transfer join)
  (make-domain name transfer join same-fact ignore-guard))
(define (component v name)
  (and (pair? v) (cond [(assq name v) => cdr] [else #f])))
(define (put-component v name value)
  (let ([tail (remp (lambda (entry) (eq? (car entry) name)) v)])
    (if value (cons (cons name value) tail) tail)))
(define (ai-known? v) (and (component v 'constant) #t))
(define (ai-constant v) (car (component v 'constant)))
(define (ai-top? v) (null? v))
(define (ai-join a b . widen)
  (cond [(eq? a 'bottom) b] [(eq? b 'bottom) a]
        [else
         (let* ([one (component a 'constant)] [two (component b 'constant)]
                [init (if (and one (equal? one two)) (list (cons 'constant one)) '())])
           (reduce-product
            (fold-left
             (lambda (acc d)
               (let* ([k (domain-name d)] [x (component a k)] [y (component b k)]
                      [combine (if (and (pair? widen) (car widen)) (domain-widen d) (domain-join d))]
                      [v (and x y (combine x y))])
                 (if v (cons (cons k v) acc) acc)))
             init (current-domains))))]))
(define (ai-transfer op args data env)
  (let* ([lit? (eq? op 'literal)]
         [base (if (and lit? (or (scalar? data) (symbol? data) (null? data)))
                   (list (list 'constant data)) '())])
    (let loop ([ds (current-domains)] [acc base])
      (if (null? ds) (reduce-product acc)
          (let* ([d (car ds)] [v ((domain-transfer d) op args data env)])
            (cond [(projection? v)
                   (let ([x (projection-facts v)])
                     (when (ai-known? x) ((on-proof) (domain-name d) op (ai-constant x)))
                     x)]
                  [(proof? v)
                   (when lit? (error 'domain "literal transfer must return a component"))
                   ((on-proof) (domain-name d) op (proof-value v))
                   (ai-literal (proof-value v))]
                  [v (loop (cdr ds) (cons (cons (domain-name d) v) acc))]
                  [else (loop (cdr ds) acc)]))))))
(define (ai-literal v) (ai-transfer 'literal '() v '()))
(define (ai-assume env test truth)
  ;; Analysing an operand here never invokes the world's effect handlers.
  (let ([args (if (and (pair? test) (memq (car test) '(< =)))
                  (map (lambda (t) (ai-eval t env)) (cdr test)) '())])
    (fold-left (lambda (e d) ((domain-assume d) e test truth args)) env (current-domains))))
(define (ai-seed spec)
  (case (car spec)
    [(value) (ai-literal (cadr spec))]
    [(int)
     (unless (and (= (length spec) 3) (for-all int-literal? (cdr spec)) (<= (cadr spec) (caddr spec)))
       (error 'analyze "invalid integer bounds" spec))
     (ai-transfer 'integer '() (list (gensym "i") (cadr spec) (caddr spec)) '())]
    [(text) (ai-transfer 'text '() (cadr spec) '())]
    [(array)
     (unless (and (= 2 (length spec)) (fixnum? (cadr spec)) (>= (cadr spec) 0))
       (error 'analyze "invalid array length" spec))
     (ai-transfer 'array-input '() (cadr spec) '())]
    [(states) (ai-transfer 'states '() (cdr spec) '())]
    [(shape) (ai-transfer 'shape '() (cdr spec) '())]
    [(unknown) '()]
    [else (error 'analyze "unknown input specification" spec)]))
(define (ai-environment specs)
  (map (lambda (s) (cons (car s) (ai-seed (cdr s)))) specs))

;; Use the current result as the answer at a back edge. Join arguments
;; and answers monotonically. Drop unstable components after eight rounds.
;; If even a custom widening doesn't settle, return top, never a guess.
(define (ai-rec name param body env initial)
  (let loop ([input initial] [output 'bottom] [i 0])
    ((on-iteration) name i)
    (if (>= i 24) '()
        (let ([calls 'bottom])
          (define (recur a)
            (set! calls (ai-join calls a))
            output)
          (let* ([bindings (cons (cons param input)
                                 (cons (cons name (list (cons 'call recur))) env))]
                 [v (ai-eval body bindings)]
                 [next-in (ai-join input calls (>= i 8))]
                 [next-out (ai-join output v (>= i 8))])
            (if (and (equal? input next-in) (equal? output next-out))
                next-out
                (loop next-in next-out (+ i 1))))))))
;; One shared budget also covers untyped self-application and nested loops.
;; Returning top is safe if an expression is too costly to interpret.
(define ai-fuel (make-parameter #f))
(define (ai-eval e env)
  (let ([fuel (ai-fuel)])
    (cond [(not fuel) (parameterize ([ai-fuel (box 20000)]) (ai-eval e env))]
          [(zero? (unbox fuel)) '()]
          [else (set-box! fuel (- (unbox fuel) 1)) (ai-eval* e env)])))
(define (ai-eval* e env)
  (define (sub x) (ai-eval x env))
  (define (call f a)
    (cond [(or (eq? f 'bottom) (eq? a 'bottom)) 'bottom]
          [(component f 'call) => (lambda (k) (k a))]
          [else '()]))
  (define (primitive op args)
    (cond [(memq 'bottom args) 'bottom]
          [(eq? op 'defer) '()]
          [(eq? op 'trace) (car args)]
          [(and (memq op '(car cdr)) (component (car args) 'shape)
                (vector-ref (component (car args) 'shape) 4))
           => (lambda (children) ((if (eq? op 'car) car cdr) children))]
          [(eq? op 'random)
           (let ([r (component (car args) 'interval)]
                 [v (and (ai-known? (car args)) (ai-constant (car args)))])
             (ai-transfer op args (list (gensym "draw")
                                        (cond [(and (int-literal? v) (> v 0)) (- v 1)]
                                              [(and r (> (cdr r) 0)) (- (cdr r) 1)]
                                              [else #f])) env))]
          [(and (memq op '(+ - * / min max < = number? symbol? pair? null? list? string=? prefix? string-append))
                (for-all ai-known? args))
           (guard (ex [(error? ex) '()]) (ai-literal (perform op (map ai-constant args))))]
          [else (ai-transfer op args #f env)]))
  (cond
    [(symbol? e) (cond [(assq e env) => cdr] [else '()])]
    [(scalar? e) (ai-literal e)]
    [(not (pair? e)) '()]
    [else
     (case (car e)
       [(quote) (ai-literal (cadr e))]
       [(static persistent) (sub (cadr e))]
       [(dynamic) '()]
       [(let)
        (let bind ([bs (cadr e)] [rho env])
          (if (null? bs) (ai-eval (caddr e) rho)
              (let ([v (ai-eval (cadar bs) rho)])
                (if (eq? v 'bottom) 'bottom
                    (bind (cdr bs) (cons (cons (caar bs) v) rho))))))]
       [(if)
        (let ([p (sub (cadr e))])
          (cond [(eq? p 'bottom) 'bottom]
                [(ai-known? p) (sub (if (ai-constant p) (caddr e) (cadddr e)))]
                [else (ai-join (ai-eval (caddr e) (ai-assume env (cadr e) #t))
                               (ai-eval (cadddr e) (ai-assume env (cadr e) #f)))]))]
       [(lambda)
        (list (cons 'call (lambda (a) (ai-eval (caddr e) (cons (cons (caadr e) a) env)))))]
       [(rec)
        (list (cons 'call (lambda (a) (ai-rec (cadr e) (caaddr e) (car (last-pair e)) env a))))]
       [(prim)
        (let ([name (sub (cadr e))])
          (if (and (ai-known? name) (assq (ai-constant name) arities))
              (let curry ([xs '()])
                (if (= (length xs) (arity (ai-constant name)))
                    (primitive (ai-constant name) (reverse xs))
                    (list (cons 'call (lambda (a) (curry (cons a xs)))))))
              '()))]
       [else (if (assq (car e) arities)
                 (primitive (car e) (map sub (cdr e)))
                 (fold-left call (sub (car e)) (map sub (cdr e))))])]))

(define (analyze e . specs)
  (ai-eval e (ai-environment (if (null? specs) '() (car specs)))))
(define (using-domains ds thunk)
  (let ([names (map domain-name ds)])
    (unless (and (= (length names) (length (union names))) (for-all symbol? names)
                 (not (exists (lambda (n) (memq n '(constant call constraints))) names)))
      (error 'using-domains "duplicate or reserved domain name" names))
    (parameterize ([current-domains ds]) (thunk))))
