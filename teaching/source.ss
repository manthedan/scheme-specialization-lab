;; First-order scalar helpers on suffixes. Use only the source at the
;; compiler boundary. A miss leaves the original implementation available.
(define (refuse reason . xs) (rec-reject reason xs))
(define (require-rule ok why) (unless ok (refuse why)))
(define (attempt-rule thunk)
  (guard (ex [(discovery-miss? ex) #f]) (thunk)))
(define (scalar-op? op) (memq op '(+ - * min max < =)))
(define (has-name? v x) (or (eq? x v) (and (pair? x) (exists (lambda (y) (has-name? v y)) x))))
(define (tsub e env)
  (cond [(symbol? e) (cond [(assq e env) => cdr] [else e])]
        [(pair? e) (cons (car e) (map (lambda (a) (tsub a env)) (cdr e)))]
        [else e]))
(define (demand-number x) (require-rule (or (memq x '(x z q d)) (pair? x) (exact-real? x)) "expected a scalar") x)
(define (literal? x) (or (boolean? x) (exact-real? x)))
(define (shape? e op n) (and (pair? e) (eq? (car e) op) (= (length (cdr e)) n)))
(define (op2 op a b)
  (demand-number a) (demand-number b)
  (if (and (exact-real? a) (exact-real? b)) (perform op (list a b)) (list op a b)))

;; Specialize just the list constructor and selected helper arguments.
;; Leave recursive results uninterpreted. An occurrence of (old ...) is
;; guaranteed to use exactly the next suffix.
(define (unfold-helper f kind args)
  (define fuel 5000)
  (define (walk e env)
    (define (go x) (walk x env))
    (set! fuel (- fuel 1))
    (when (< fuel 0) (refuse "helper too large"))
    (cond
      [(symbol? e) (cond [(assq e env) => cdr] [else (refuse "free variable" e)])]
      [(literal? e) e]
      [(shape? e 'let 2)
       (walk (caddr e) (fold-left (lambda (rho b)
                                    (when (eq? (car b) (car f)) (refuse "shadowed call"))
                                    (cons (cons (car b) (walk (cadr b) rho)) rho))
                                  env (cadr e)))]
      [(shape? e 'if 3)
       (let ([t (go (cadr e))])
         (cond [(boolean? t) (go (if t (caddr e) (cadddr e)))]
               [(and (shape? t 'if 3) (eq? #f (caddr t)) (eq? #t (cadddr t)))
                (list 'if (cadr t) (go (cadddr e)) (go (caddr e)))]
               [(and (pair? t) (memq (car t) '(< =)))
                (list 'if t (go (caddr e)) (go (cadddr e)))]
               [else (refuse "need a static mode or comparison")]))]
      [(and (pair? e) (memq (car e) '(null? pair? car cdr)) (= 2 (length e)))
       (let ([v (go (cadr e))])
         (cond [(memq (car e) '(pair? null?))
                (require-rule (or (eq? v '%input) (eq? v '%tail)) "expected a list cursor")
                (let ([present (if (eq? v '%input) (not (eq? kind 'empty)) (eq? kind 'more))])
                  (if (eq? (car e) 'pair?) present (not present)))]
               [(and (eq? v '%input) (not (eq? kind 'empty)))
                (if (eq? (car e) 'car) 'x '%tail)]
               [(and (eq? v '%input) (eq? kind 'empty)) (refuse "partial empty constructor")]
               [else (refuse "unguarded or nested projection")]))]
      [(and (pair? e) (scalar-op? (car e)) (= 3 (length e))) (op2 (car e) (go (cadr e)) (go (caddr e)))]
      [(and (shape? e (car f) (length (cadr f))) (eq? (go (cadr e)) '%tail))
       (cons 'old (map (lambda (a)
                         (let ([v (go a)])
                           (when (or (memq v '(%input %tail)) (has-name? 'old v))
                             (refuse "nested or list arguments"))
                           v)) (cddr e)))]
      [else (refuse "unsupported helper expression" e)]))
  (require-rule (= (length args) (length (cdadr f))) "wrong helper arity")
  (walk (caddr f) (map cons (cadr f) (cons '%input args))))

;; Add a parallel cursor to the client. Advancing the input advances the
;; cursor by exactly one, preserving arbitrary pure prefix computations.
(define (rewrite-client defs at)
  (define h (car defs))
  (define f (cadr defs))
  (define xs (caadr f))
  (define names (map car defs))
  (define (walk e env)
    (define (go a) (walk a env))
    (cond [(literal? e) e]
          [(symbol? e) (require-rule (memq e env) "unbound or higher order") e]
          [(shape? e 'let 2)
           (let loop ([bs (cadr e)] [scope env] [rev '()])
             (if (null? bs) (list 'let (reverse rev) (walk (caddr e) scope))
                 (let ([v (caar bs)])
                   (require-rule (not (memq v (cons xs names))) "shadowed cursor or call")
                   (loop (cdr bs) (cons v scope) (cons (list v (walk (cadar bs) scope)) rev)))))]
          [(or (shape? e (car f) (length (cadr f))) (shape? e (car h) (length (cadr h))))
           (let* ([next? (equal? (cadr e) (list 'cdr xs))] [ps (map go (cddr e))]
                  [cursor (if next? '(cdr $rows) '$rows)])
             (if (eq? (car e) (car h))
                 (begin (require-rule (or next? (eq? xs (cadr e))) "not a suffix lookup")
                        (at (list 'car cursor) ps))
                 (begin (require-rule next? "nonlocal recursion")
                        (append (list (car f) (cadr e)) ps (list cursor)))))]
          [(or (shape? e 'if 3)
               (and (pair? e) (or (scalar-op? (car e)) (eq? 'cons (car e))) (= (length e) 3))
               (and (pair? e) (memq (car e) '(car cdr null? pair?)) (= (length e) 2)))
           (cons (car e) (map go (cdr e)))]
          [else (refuse "outside pure cursor language" e)]))
  (list (car f) (append (cadr f) '($rows)) (walk (caddr f) (cadr f))))
(define (client-start defs)
  (let ([f (cadr defs)] [entry (car (last-pair defs))])
    (if (= 2 (length defs)) '()
        (let ([e (caddr entry)])
          (require-rule (and (shape? e (car f) (length (cadr f)))
                             (eq? (cadr e) (caadr entry)) (for-all literal? (cddr e))) "nonliteral wrapper")
          (cddr e)))))
(define (teaching-task source)
  (define defs (struct-definitions source 1))
  (define sites '())
  (require-rule (and (memv (length defs) '(2 3))
                     (not (exists (lambda (s) (has-name? s defs))
                                  '($rows $lookup $in $build $safe $rest $push $seed $table)))) "expected a scanner and a client")
  (client-start defs)
  (rewrite-client defs (lambda (cursor args) (set! sites (cons args sites)) 0))
  (require-rule (pair? sites) "no helper calls")
  (cons defs sites))

;; Summary operations are closed over the grammar's private names.
(define (emit-client task init update lookup-body)
  (let* ([defs (car task)] [f (cadr defs)]
         [client (rewrite-client defs (lambda (cursor args) (cons '$lookup (cons cursor args))))]
         [lookup-proc (fold-right (lambda (v body) (list 'lambda (list v) body)) lookup-body
                                  (cons 'state (map slot-name (iota (length (cdadar defs))))))])
    `(lambda ($in)
       (let (($safe (rec valid (zs)
                      (if (null? zs) #t (if (pair? zs) (if (whole? (car zs)) (valid (cdr zs)) #f) #f)))))
         (if ($safe $in)
             (let (($lookup ,lookup-proc)
                   ($seed ,init)
                   ($push (lambda (zs) (lambda (state) (let ((x (car zs))) ,update))))
                   ($table ((rec $build (zs)
                              (if (null? zs) (cons $seed '())
                                  (let (($rest ($build (cdr zs))))
                                    (cons ($push zs (car $rest)) $rest)))) $in))
                   ,@(rec-bindings (list client)))
               (,(car f) $in ,@(client-start defs) $table))
             (,(struct-original defs) $in))))))
