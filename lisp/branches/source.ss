;; First-order Scheme, read as data. A branch consumes one list cell
;; and supplies simultaneous polynomial updates for its scalar arguments.
;; The wrapper supplies the initial scalar tuple. No state enumeration.
(define-record-type branch-model (fields defs names vars initial mode goal tree))
(define (branch-bad reason datum) (rec-reject reason datum))
(define branch-degree (make-parameter 16))
(define (branch-limit p)
  (unless (and (<= (length p) 128)
               (for-all (lambda (t) (and (<= (length (car t)) (branch-degree))
                                         (<= (bitwise-length (abs (numerator (cdr t)))) 4096)
                                         (<= (bitwise-length (denominator (cdr t))) 4096))) p))
    (branch-bad "symbolic polynomial exceeds budget" 'branches))
  p)
(define (branch-product a b)
  (when (> (* (length a) (length b)) 2048) (branch-bad "product exceeds budget" 'branches))
  (branch-limit (p* a b)))
(define (positive-poly? p) (for-all (lambda (t) (positive? (cdr t))) p))
(define (branch-subst p env)
  (fold-left (lambda (out t)
               (branch-limit
                 (p+ out (fold-left (lambda (r x) (branch-product r (lookup x env)))
                                    (pconst (cdr t)) (car t)))))
             '() p))
(define (branch-leaves t)
  (if (eq? (car t) 'paths) (list (cdr t))
      (append (branch-leaves (caddr t)) (branch-leaves (cadddr t)))))
(define (read-branches source)
  (define (bad e) (branch-bad "unsupported branching recursion" e))
  ;; The common reader expands these forms before this pass runs.
  ;; A lexical binding of one of them could change that meaning.
  (define (ordinary-name? x)
    (not (memq x '(define begin cond else and or let* not positive? negative? zero? cadr cddr > >= <=))))
  (unless (and (list? source) (= (length source) 3) (eq? (car source) 'begin)) (bad source))
  (let* ([defs (struct-definitions source 1)] [worker (car defs)] [entry (cadr defs)]
         [args (cadr worker)] [xs (car args)] [names (cdr args)] [body (caddr worker)]
         [start (caddr entry)] [self (car worker)]
         [vars (map (lambda (i) (string->symbol (format "v~a" i))) (iota (length names)))]
         [env (cons (cons xs 'stream) (map (lambda (x v) (cons x (pvar v))) names vars))]
         [fuel 16000])
    (define (spend!)
      (set! fuel (- fuel 1))
      (when (< fuel 0) (branch-bad "source budget exceeded" self)))
    (define (form? e op n)
      (and (list? e) (pair? e) (eq? (car e) op) (= n (length (cdr e)))))
    (define (extend e rho live? k)
      (let bind ([bs (cadr e)] [r rho])
        (if (null? bs) (k (caddr e) r)
            (let ([x (caar bs)] [v (value (cadar bs) r live?)])
              (when (or (assq x defs) (not (ordinary-name? x))) (bad x))
              (bind (cdr bs) (cons (cons x v) r))))))
    (define (value e rho live?)
      (spend!)
      (cond
        [(exact-real? e) (branch-limit (pconst e))]
        [(symbol? e) (cond [(assq e rho) => cdr] [else (bad e)])]
        [(form? e 'let 2) (extend e rho live? (lambda (x r) (value x r live?)))]
        [(and live? (or (form? e 'car 1) (form? e 'cdr 1))
              (eq? (value (cadr e) rho live?) 'stream))
         (if (eq? (car e) 'car) (pvar 'item) 'tail)]
        [(and (pair? e) (memq (car e) '(+ - *)) (form? e (car e) 2))
         (branch-limit ((case (car e) [(+) p+] [(-) p-] [(*) branch-product])
                        (scalar (cadr e) rho live?) (scalar (caddr e) rho live?)))]
        [else (bad e)]))
    (define (scalar e rho live?)
      (let ([v (value e rho live?)]) (unless (list? v) (bad e)) v))
    ;; A positive test on a nonnegative polynomial becomes an OR of
    ;; conjunctions. The Scheme reader has already lowered and/or to if.
    (define (positive-goal e rho)
      (cond [(boolean? e) (pconst (if e 1 0))]
            [(form? e 'let 2) (extend e rho #f positive-goal)]
            [(and (form? e '< 2) (equal? 0 (cadr e)))
             (let ([p (scalar (caddr e) rho #f)])
               (unless (positive-poly? p) (bad e)) p)]
            [(and (form? e 'if 3) (eq? #t (caddr e)))
             (branch-limit (p+ (positive-goal (cadr e) rho) (positive-goal (cadddr e) rho)))]
            [(and (form? e 'if 3) (eq? #f (cadddr e)))
             (branch-product (positive-goal (cadr e) rho) (positive-goal (caddr e) rho))]
            [else (bad e)]))
    (define (test e rho)
      (unless (or (form? e '= 2) (form? e '< 2)) (bad e))
      (cons (car e)
            (map (lambda (x)
                   (let ([p (scalar x rho #t)])
                     (cond [(equal? p (pvar 'item)) 'item] [(p-number p) => values] [else (bad x)])))
                 (cdr e))))
    (define (paths e rho bool?)
      (spend!)
      (cond [(form? e 'let 2) (extend e rho #t (lambda (x r) (paths x r bool?)))]
            [(and (form? e self (length args)) (eq? 'tail (value (cadr e) rho #t)))
             (list (map (lambda (arg)
                          (let ([p (scalar arg rho #t)])
                            (when (and bool? (not (positive-poly? p))) (bad arg)) p))
                        (cddr e)))]
            [(and bool? (form? e 'if 3) (eq? #t (caddr e)))
             (append (paths (cadr e) rho #t) (paths (cadddr e) rho #t))]
            [(and (not bool?) (form? e '+ 2))
             (append (paths (cadr e) rho #f) (paths (caddr e) rho #f))]
            [else (bad e)]))
    (define (step e rho bool?)
      (cond [(form? e 'let 2) (extend e rho #t (lambda (x r) (step x r bool?)))]
            [(and (form? e 'if 3) (not (eq? #t (caddr e))))
             (list 'if (test (cadr e) rho) (step (caddr e) rho bool?) (step (cadddr e) rho bool?))]
            [else (cons 'paths (paths e rho bool?))]))
    (unless (and (<= 1 (length vars) 96) (for-all ordinary-name? (append args (cadr entry)))
                 (form? start self (length args)) (eq? (cadr start) (caadr entry))
                 (for-all exact-real? (cddr start))
                 (form? body 'if 3)
                 (or (equal? (cadr body) (list 'null? xs)) (equal? (cadr body) (list 'pair? xs))))
      (bad source))
    (let* ([empty? (eq? 'null? (caadr body))]
           [base (if empty? (caddr body) (cadddr body))]
           [live (if empty? (cadddr body) (caddr body))]
           [number (guard (ex [(discovery-miss? ex) #f]) (scalar base env #f))]
           [goal (or number (parameterize ([branch-degree 96]) (positive-goal base env)))]
           [tree (step live env (not number))] [leaves (branch-leaves tree)])
      (unless (and (<= (length leaves) 20) (for-all (lambda (xs) (<= (length xs) 96)) leaves)
                   (or number (for-all (lambda (x) (>= x 0)) (cddr start))))
        (bad source))
      (make-branch-model defs names vars (cddr start) (if number 'sum 'may) goal tree))))
