;; The checked surface is a first-order typed subset with lexical functions.
;; A judgment is (type availability immediate-effects elaborated-expression).
;; An arrow also stores effects latent until application and capture safety.
(define (ty j) (car j))
(define (availability j) (cadr j))
(define (effects j) (caddr j))
(define (expression j) (cadddr j))
(define (known? j) (eq? (availability j) 'Static))
(define (base-type? t) (memq t '(Num Bool Text Token)))
(define (arrow? t) (and (pair? t) (eq? (car t) '->)))
(define (persistent-type? t)
  (if (arrow? t) (eq? (list-ref t 4) 'Persistent) (not (eq? t 'Token))))
(define (storage t) (if (persistent-type? t) 'Persistent 'Local))
(define (combine-effects . groups)
  (filter (lambda (op) (exists (lambda (xs) (memq op xs)) groups))
          '(clock read-file random input trace fresh)))
(define (expect want got form)
  (unless (equal? want got) (error 'check "type mismatch" form 'wanted want 'got got)))
(define (facts j)
  (list (availability j) (storage (ty j)) (ty j) (cons 'needs (effects j))))
;; Primitive names and syntax are reserved in operator position in core.
;; Reject shadowing here so elaboration and type checking agree.
(define (binder? name)
  (and (symbol? name) (not (assq name arities))
       (not (memq name '(if quote rec lambda prim let static dynamic persistent)))))
(define (check expr)
  (define (judge e env)
    (define (sub v) (judge v env))
    (define (size n)
      (unless (= (length e) n) (error 'check "wrong number of arguments" e)))
    (define (primitive params output fx)
      (size (+ 1 (length params)))
      (let* ([args (map sub (cdr e))]
             [code (cons (car e) (map expression args))]
             [all-fx (apply combine-effects fx (map effects args))])
        (expect params (map ty args) e)
        (if (and (null? all-fx) (for-all known? args) (for-all scalar? (cdr code)))
            (list output 'Static '() (perform (car e) (cdr code)))
            (list output 'Dynamic all-fx code))))
    (cond
      [(scalar? e) (list (cond [(string? e) 'Text] [(boolean? e) 'Bool] [else 'Num])
                          'Static '() e)]
      [(symbol? e) (lookup e env)]
      [(not (and (list? e) (pair? e))) (error 'check "bad expression" e)]
      [else
       (case (car e)
         [(static dynamic persistent)
          (size 2)
          (let ([a (sub (cadr e))])
            (case (car e)
              [(static)
               (unless (known? a) (error 'static "depends on a later value" e)) a]
              [(persistent)
               (unless (persistent-type? (ty a)) (error 'persistent "captures local data" e)) a]
              [(dynamic)
               (unless (base-type? (ty a)) (error 'dynamic "expected a base value" e))
               (list (ty a) 'Dynamic (effects a) (list 'dynamic (expression a)))]))]
         [(let)
          (size 3)
          (let loop ([bs (cadr e)] [env env])
            (if (null? bs) (judge (caddr e) env)
                (let* ([b (car bs)]
                       [_ (unless (and (list? b) (= (length b) 2) (binder? (car b)))
                            (error 'check "bad or reserved binding" b))]
                       [name (car b)] [a (judge (cadr b) env)]
                       [inline? (and (known? a) (scalar? (expression a)))]
                       [ref (list (ty a) (availability a) '() (if inline? (expression a) name))]
                       [body (loop (cdr bs) (cons (cons name ref) env))]
                       [fx (combine-effects (effects a) (effects body))])
                  (if inline? body
                      (list (ty body)
                            (if (and (known? a) (known? body)) 'Static 'Dynamic) fx
                            `(let ((,name ,(expression a))) ,(expression body)))))))]
         [(if)
          (size 4)
          (let ([p (sub (cadr e))] [a (sub (caddr e))] [b (sub (cadddr e))])
            (expect 'Bool (ty p) e)
            (expect (ty a) (ty b) e)
            (if (boolean? (expression p))
                (if (expression p) a b)
                (list (ty a) 'Dynamic (combine-effects (effects p) (effects a) (effects b))
                      (list 'if (expression p) (expression a) (expression b)))))]
         [(lambda rec)
          (let* ([rec? (eq? (car e) 'rec)] [_ (size (if rec? 5 3))]
                 [name (and rec? (cadr e))] [param (if rec? (caddr e) (cadr e))]
                 [arg (car param)] [domain (cadr param)] [result (and rec? (cadddr e))]
                 [body (car (last-pair e))]
                 [captures (restrict env (free (core e)))]
                 [safe (if (for-all (lambda (b) (persistent-type? (ty (cdr b)))) captures)
                           'Persistent 'Local)]
                 [phase (if (for-all (lambda (b) (known? (cdr b))) captures) 'Static 'Dynamic)]
                 [arg-info (cons arg (list domain 'Dynamic '() arg))])
            (unless (and (binder? arg) (base-type? domain) (= 2 (length param))
                         (or (not rec?) (and (binder? name) (not (eq? name arg)) (base-type? result))))
              (error 'check "bad function signature" e))
            ;; Solve the finite effect equation for recursive calls.
            (let loop ([latent '()])
              (let* ([self-type (list '-> domain result latent safe)]
                     [env* (if rec? (cons (cons name (list self-type phase '() name)) env) env)]
                     [b (judge body (cons arg-info env*))])
                (when rec? (expect result (ty b) e))
                (if (and rec? (not (equal? (effects b) latent)))
                    (loop (effects b))
                    (let ([sig (list '-> domain (ty b) (effects b) safe)])
                      (list sig phase '()
                            (if rec? `(rec ,name (,arg) ,sig ,(expression b))
                                `(lambda (,arg) ,(expression b)))))))))]
         [(string-append) (primitive '(Text Text) 'Text '())]
         [(prefix? string=?) (primitive '(Text Text) 'Bool '())]
         [(+ - * /) (primitive '(Num Num) 'Num '())]
         [(< =) (primitive '(Num Num) 'Bool '())]
         [(same?) (primitive '(Token Token) 'Bool '())]
         [(fresh) (primitive '(Text) 'Token '(fresh))]
         [(parse) (primitive '(Text) 'Num '())]
         [(clock) (primitive '() 'Num '(clock))]
         [(read-file) (primitive '(Text) 'Text '(read-file))]
         [(random) (primitive '(Num) 'Num '(random))]
         [(input) (primitive '(Text) 'Num '(input))]
         [(trace) (primitive '(Num) 'Num '(trace))]
         [else
          (size 2)
          (let* ([f (sub (car e))] [a (sub (cadr e))] [t (ty f)])
            (unless (arrow? t) (error 'check "expected a function" e))
            (expect (cadr t) (ty a) e)
            (list (caddr t) 'Dynamic (combine-effects (effects f) (effects a) (cadddr t))
                  (list (expression f) (expression a))))])]))
  (judge expr '()))

(define (prepare e modes)
  (let ([j (check e)])
    (unless (memq (ty j) '(Num Bool Text)) (error 'prepare "expected a scalar result" (ty j)))
    (list (facts j) (collapse (tower (expression j) modes)))))
