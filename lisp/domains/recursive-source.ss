;; First-order list programs. Definitions see themselves and earlier
;; helpers. Lower the Scheme spelling to exactly the guest's rec/lambda.
(define (recursive-source? e)
  (and (pair? e)
       (or (memq (car e) '(define begin rec lambda))
           (and (eq? (car e) 'let) (list? e) (= 3 (length e))
                (pair? (caddr e)) (memq (caaddr e) '(rec lambda))))))
(define (rec-reject why datum) (error 'incrementalize why datum))
(define (rec-definitions source . entry-arity)
  (define scheme? (memq (car source) '(begin define)))
  (define (bad x) (rec-reject "unsupported recursive syntax" x))
  (define (unique? names)
    (and (for-all binder? names) (= (length names) (length (union names)))))
  (define (lower e)
    (define (unary) (unless (= 2 (length e)) (bad e)) (lower (cadr e)))
    (cond
      [(or (symbol? e) (boolean? e) (exact-real? e)) e]
      [(not (and (list? e) (pair? e) (symbol? (car e)))) (bad e)]
      [else
       (case (car e)
         [(max min)
          (unless (>= (length e) 3) (bad e))
          (let combine ([args (map lower (cdr e))])
            (if (null? (cdr args)) (car args)
                (list (car e) (car args) (combine (cdr args)))))]
         [(and or)
          (let loop ([args (cdr e)])
            (cond [(null? args) (eq? (car e) 'and)]
                  [(null? (cdr args)) (lower (car args))]
                  [(eq? (car e) 'and) `(if ,(lower (car args)) ,(loop (cdr args)) #f)]
                  [else `(if ,(lower (car args)) #t ,(loop (cdr args)))]))]
         [(cond)
          (let loop ([clauses (cdr e)])
            (unless (and (pair? clauses) (list? (car clauses)) (= 2 (length (car clauses))))
              (bad e))
            (if (eq? 'else (caar clauses))
                (begin (unless (null? (cdr clauses)) (bad e)) (lower (cadar clauses)))
                `(if ,(lower (caar clauses)) ,(lower (cadar clauses)) ,(loop (cdr clauses)))))]
         [(positive?) `(< 0 ,(unary))]
         [(negative?) `(< ,(unary) 0)]
         [(zero?) `(= ,(unary) 0)]
         [(cadr) `(car (cdr ,(unary)))]
         [(cddr) `(cdr (cdr ,(unary)))]
         [(> <= >=)
          (unless (= 3 (length e)) (bad e))
          (let ([a (lower (cadr e))] [b (lower (caddr e))])
            (case (car e)
              [(>) `(< ,b ,a)] [(<=) `(if (< ,b ,a) #f #t)]
              [else `(if (< ,a ,b) #f #t)]))]
         [(not)
          (let ([arg (unary)])
            (cond [(and (pair? arg) (eq? (car arg) 'null?)) (cons 'pair? (cdr arg))]
                  [(and (pair? arg) (eq? (car arg) 'pair?)) (cons 'null? (cdr arg))]
                  [else `(if ,arg #f #t)]))]
         [(let let*)
          (unless (and (= (length e) 3) (list? (cadr e))
                       (for-all (lambda (b) (and (list? b) (= 2 (length b)) (binder? (car b)))) (cadr e)))
            (bad e))
          (let* ([bs (cadr e)] [names (map car bs)]
                 [vals (map (lambda (b) (lower (cadr b))) bs)] [body (lower (caddr e))])
            (if (and scheme? (eq? (car e) 'let) (> (length bs) 1))
                (let ([temps (map (lambda (_) (gensym "tmp")) names)])
                  (unless (unique? names) (bad bs))
                  `(let ,(append (map list temps vals) (map list names temps)) ,body))
                `(let ,(map list names vals) ,body)))]
         [else (cons (car e) (map lower (cdr e)))])]))
  (define (scheme-def d)
    (unless (and (list? d) (= (length d) 3) (eq? (car d) 'define)
                 (list? (cadr d)) (>= (length (cadr d)) 2)) (bad d))
    (list (caadr d) (cdadr d) (lower (caddr d))))
  (define (guest-def d name)
    (unless (and (list? d) (pair? d)) (bad d))
    (let* ([self (eq? 'rec (car d))]
           [key (if self (cadr d) (or name (gensym "query")))]
           [args (if self (cddr d) (cdr d))])
      (unless (and (or self (eq? 'lambda (car d))) (or (not name) (eq? key name))
                   (= (length args) 2) (list? (car args)) (= (length (car args)) 1))
        (bad d))
      (list key (car args) (lower (cadr args)))))
  (let* ([defs
          (case (car source)
            [(begin) (map scheme-def (cdr source))]
            [(define) (list (scheme-def source))]
            [(let)
             (append (map (lambda (b)
                            (unless (and (list? b) (= (length b) 2)) (bad b))
                            (guest-def (cadr b) (car b))) (cadr source))
                     (list (guest-def (caddr source) #f)))]
            [else (list (guest-def source #f))])]
         [names (map car defs)])
    (unless (and (pair? defs) (unique? names)
                 (not (exists (lambda (n) (memq n '(define begin cond else and or let* not positive?
                                                     negative? zero? cadr cddr > >= <=))) names))
                 (= (if (null? entry-arity) 1 (car entry-arity)) (length (cadar (last-pair defs))))
                 (for-all (lambda (d) (unique? (append names (cadr d)))) defs))
      (bad source))
    defs))

(define (rec-bindings defs)
  (map (lambda (d)
         (let ([name (car d)] [formals (cadr d)])
           (list name
             `(rec ,name (,(car formals))
                ,(fold-right (lambda (x body) `(lambda (,x) ,body)) (caddr d) (cdr formals))))))
       defs))
(define (recursive-batch-source defs)
  `(let ,(rec-bindings defs) ,(caar (last-pair defs))))

;; An equation key is (function static-argument ...). A call at offset
;; k observes that key on the suffix obtained by dropping k elements.
;; Prove that all projections are guarded and every self-call shrinks.
;; Lower bound on list length along all paths yielding a given truth
;; value. Conjunction of facts takes max. Joining paths takes min.
;; Impossible paths are the identity of that join.
(define (required-depth t truth)
  (cond [(boolean? t) (if (eq? truth t) 0 +inf.0)]
        [(not (pair? t)) 0]
        [(eq? (car t) (if truth 'present 'empty)) (+ 1 (cadr t))]
        [(eq? (car t) 'if)
         (min (max (required-depth (cadr t) #t) (required-depth (caddr t) truth))
              (max (required-depth (cadr t) #f) (required-depth (cadddr t) truth)))]
        [else 0]))

(define (rec-equations defs . requires-nonempty)
  (define keys '())
  (define types '())
  (define budget 12000)
  (define (bad why x) (rec-reject why x))
  (define (fresh-key! key)
    (unless (assoc key types)
      (when (>= (length keys) 64) (bad "more than 64 recursive call configurations" key))
      (set! keys (append keys (list key)))
      (set! types (cons (cons key (box #f)) types)))
    (cdr (assoc key types)))
  (define (root t) (if (and (box? t) (unbox t)) (root (unbox t)) t))
  (define (unify t u e)
    (let ([x (root t)] [y (root u)])
      (cond [(eq? x y) x]
            [(box? x) (set-box! x y) y] [(box? y) (set-box! y x) x]
            [else (bad "incompatible types in recursive query" e)])))
  (define (literal v)
    (when (and (exact-real? v)
               (> (max (bitwise-length (numerator v)) (bitwise-length (denominator v))) 4096))
      (bad "static arithmetic exceeds 4096 bits" (car keys)))
    (cons (if (boolean? v) 'Bool 'Rat) v))
  (define (compile-key key)
    (define def (assq (car key) defs))
    (define params (cadr def))
    (define (walk e env depth)
      (define (sub x) (walk x env depth))
      (define (cursor x)
        (let ([v (sub x)])
          (unless (eq? (car v) 'List) (bad "expected a list suffix" x))
          (cdr v)))
      (define (arity! n) (unless (= (length e) (+ n 1)) (bad "wrong arity" e)))
      (define (scalar v) (when (eq? (car v) 'List) (bad "expected a scalar" e)) v)
      (set! budget (- budget 1))
      (when (negative? budget) (bad "equation budget exhausted" key))
      (cond
        [(symbol? e) (cond [(assq e env) => cdr] [else (bad "unbound variable" e)])]
        [(not (pair? e)) (literal e)]
        [else
         (case (car e)
           [(let)
            (let bind ([bs (cadr e)] [rho env])
              (if (null? bs) (walk (caddr e) rho depth)
                  (let ([name (caar bs)] [v (walk (cadar bs) rho depth)])
                    (when (assq name defs) (bad "binding shadows a function" name))
                    (bind (cdr bs) (cons (cons name v) rho)))))]
           [(null? pair? car cdr)
            (arity! 1)
            (let ([k (cursor (cadr e))])
              (case (car e)
                [(null? pair?)
                 (let ([empty? (eq? (car e) 'null?)])
                   (cons 'Bool (if (< k depth) (not empty?)
                                   (list (if empty? 'empty 'present) k))))]
                [else
                 (unless (< k depth) (bad "unguarded list access" e))
                 (if (eq? (car e) 'cdr) (cons 'List (+ k 1)) (cons 'Rat (list 'head k)))]))]
           [(if)
            (arity! 3)
            (let* ([test (scalar (sub (cadr e)))] [t (cdr test)])
              (unify (car test) 'Bool e)
              (if (boolean? t) (sub (if t (caddr e) (cadddr e)))
                  (let* ([arm (lambda (x truth)
                                (scalar (walk x env (max depth (required-depth t truth)))))]
                         [a (arm (caddr e) #t)] [b (arm (cadddr e) #f)])
                    (cons (unify (car a) (car b) e)
                          (if (equal? (cdr a) (cdr b)) (cdr a) (list 'if t (cdr a) (cdr b)))))))]
           [(+ - * < = max min)
            (arity! 2)
            (let* ([xs (map (lambda (x) (scalar (sub x))) (cdr e))] [args (map cdr xs)])
              (for-each (lambda (x) (unify (car x) 'Rat e)) xs)
              (if (for-all exact-real? args) (literal (perform (car e) args))
                  (cons (if (memq (car e) '(< =)) 'Bool 'Rat) (cons (car e) args))))]
           [else
            (let ([callee (assq (car e) defs)])
              (unless (and callee (memq def (memq callee defs)))
                (bad "expected a pure operation or an earlier list function" e))
              (arity! (length (cadr callee)))
              (let ([k (cursor (cadr e))] [modes (map (lambda (x) (cdr (scalar (sub x)))) (cddr e))])
                ;; Split a dynamic parameter only when its possible
                ;; values are a finite tree of static alternatives.
                (define (dispatch left seen)
                  (set! budget (- budget 1))
                  (when (negative? budget) (bad "mode split budget exhausted" key))
                  (cond [(null? left)
                         (let ([next (cons (car e) (reverse seen))])
                           (cons (fresh-key! next) (list 'call next k)))]
                        [(or (boolean? (car left)) (exact-real? (car left)))
                         (dispatch (cdr left) (cons (car left) seen))]
                        [(and (pair? (car left)) (eq? 'if (caar left)))
                         (let* ([t (car left)]
                                [a (dispatch (cons (caddr t) (cdr left)) seen)]
                                [b (dispatch (cons (cadddr t) (cdr left)) seen)])
                           (cons (unify (car a) (car b) e) (list 'if (cadr t) (cdr a) (cdr b))))]
                        [else (bad "dynamic recursive parameter" e)]))
                (when (and (eq? def callee) (zero? k)) (bad "nondecreasing recursive call" e))
                (when (and (memq (car e) requires-nonempty) (<= depth k))
                  (bad "cannot establish nonempty argument" e))
                (dispatch modes '())))])]))
    (let* ([env (map cons params (cons '(List . 0) (map literal (cdr key))))]
           [v (walk (caddr def) env 0)])
      (when (eq? (car v) 'List) (bad "list-valued result" key))
      (unify (fresh-key! key) (car v) key)
      (cons key (cdr v))))
  (fresh-key! (list (caar (last-pair defs))))
  (let loop ([i 0] [table '()])
    (if (= i (length keys)) (reverse table)
        (let ([row (compile-key (list-ref keys i))])
          (loop (+ i 1) (cons row table))))))
