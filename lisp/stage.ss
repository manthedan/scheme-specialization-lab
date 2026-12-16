;; Online partial evaluation of the core. Values are known data, host
;; closures (only while specializing), or residual expressions. Pairs may
;; contain both known and unknown components. No effect handler runs here.
(define (unknown e) (vector 'unknown e))
(define (unknown? v) (and (vector? v) (eq? 'unknown (vector-ref v 0))))
(define (reify-atom v)
  (cond [(unknown? v) (vector-ref v 1)]
        [(scalar? v) v]
        [(guest-collection? v) (list 'quote v)]
        [(or (symbol? v) (null? v)) (list 'quote v)]
        [else (error 'collapse "expected a first-order result" v)]))

;; Retain the original behavior for comparisons and differential tests.
(define optimize-stage? (make-parameter #t))
;; Optional observation of concrete primitives executed at compile time.
(define observe-static-op (make-parameter #f))
(define (collapse/basic term . budget)
  (parameterize ([optimize-stage? #f]) (apply collapse term budget)))

(define (collapse term . budget)
  (collapse-with-facts term '() budget))

(define (collapse-with-facts term initial-facts budget)
  (collapse/product term
    (map (lambda (b) (cons (car b) (ai-seed (list 'int (cadr b) (cddr b))))) initial-facts)
    budget))

;; The residual code is valid for arguments satisfying these contracts.
(define (collapse-under expr specs)
  (collapse/product (core expr) (ai-environment specs) '()))

(define (collapse/product term initial-facts budget)
  (define fuel (if (pair? budget) (car budget) 5000000))
  (define serial 0)
  (define bindings '())
  (define facts (make-parameter initial-facts))
  (define memo (make-parameter #f))
  ;; Keep compile-time projections, but allocate each escaping cell once.
  ;; A cell without an entry here came from quote, including cyclic data.
  (define cells (make-eq-hashtable))
  (define (reify v)
    (cond [(not (pair? v)) (reify-atom v)]
          [(eq? (hashtable-ref cells v #f) 'local)
           (error 'collapse "cannot residualize a pair of local functions")]
          [(hashtable-ref cells v #f) => reify-atom]
          [else (list 'quote v)]))
  (define (cell a b)
    (let ([p (cons a b)])
      (define (local? v)
        (or (procedure? v) (and (pair? v) (eq? (hashtable-ref cells v #f) 'local))))
      (hashtable-set! cells p (if (or (local? a) (local? b)) 'local
                                  (emit (list 'cons (reify a) (reify b)))))
      p))
  ;; A residual effect is executed exactly once, even if its answer
  ;; is unused or used twice. Keep each branch's own effects inside it.
  (define (fresh prefix)
    (set! serial (+ serial 1))
    (let ([name (string->symbol (format "~a~a" prefix serial))])
      (if (assq name initial-facts) (fresh prefix) name)))
  (define (emit expr . opaque?)
    (let ([name (fresh "v")])
      (set! bindings (cons (list name expr) bindings))
      (when (and (optimize-stage?) (null? opaque?))
        (let ([value (ai-eval expr (facts))])
          (when (pair? value) (facts (cons (cons name value) (facts))))))
      (unknown name)))
  ;; Drop unused pair allocations when both operands have already been
  ;; evaluated. Effects, calls and potentially failing operands stay put.
  (define (live-bindings tail rev)
    (define (ready? a) (or (symbol? a) (scalar? a) (and (pair? a) (eq? (car a) 'quote))))
    (define (safe-cell? e) (and (pair? e) (eq? (car e) 'cons) (for-all ready? (cdr e))))
    (if (not (and (optimize-stage?) (exists (lambda (b) (safe-cell? (cadr b))) rev)))
        (reverse rev)
        (let loop ([bs rev] [needed (free (core tail))] [out '()])
          (if (null? bs) out
              (let* ([b (car bs)] [e (cadr b)])
                (if (and (not (memq (car b) needed)) (safe-cell? e))
                    (loop (cdr bs) needed out)
                    (loop (cdr bs) (union (remq (car b) needed) (free (core e))) (cons b out))))))))
  (define (block thunk)
    ;; Bindings generated in one arm cannot be referenced by its sibling.
    (parameterize ([facts (facts)] [memo (make-eq-hashtable)])
      (let ([outer bindings])
        (set! bindings '())
        (let* ([value (thunk)] [tail (reify value)] [here (live-bindings tail bindings)])
          (set! bindings outer)
          (if (null? here) tail (list 'let here tail))))))
  (define (branch test truth term env)
    (parameterize ([facts (if (optimize-stage?) (ai-assume (facts) test truth) (facts))])
      (block (lambda () (visit term env)))))
  (define (primitive op args)
    (cond
      [(< (length args) (arity op))
       (lambda (v) (primitive op (append args (list v))))]
      [(eq? op 'defer) (emit (reify (car args)) 'opaque)]
      [(or (request? op) (memq op '(fresh same? parse /)))
       (emit (if (eq? op 'clock) '(clock) (cons op (map reify args))))]
      [(collection-op? op)
       ;; Keep possibly failing accesses and all allocations in order.
       ;; Only remove a read when its domain also proves it is defined.
       (let* ([code (cons op (map reify args))]
              [answer (and (optimize-stage?)
                           (memq op '(array? array-length array-ref hash? hash-get hash-size hash-has?
                                      set? set-has? set-size))
                           (ai-eval code (facts)))])
         (if (ai-known? answer) (ai-constant answer) (emit code)))]
      [(eq? op 'cons) (cell (car args) (cadr args))]
      [(and (memq op '(shared? cyclic? list? even-list?))
            (pair? (car args)) (unknown? (hashtable-ref cells (car args) #f)))
       (primitive op (list (hashtable-ref cells (car args) #f)))]
      [(exists unknown? args)
       (let* ([code (cons op (map reify args))]
              [result (if (optimize-stage?) (ai-eval code (facts)) '())])
         (if (ai-known? result) (ai-constant result) (unknown code)))]
      [else
       (when (observe-static-op) ((observe-static-op) op))
       (perform op args)]))
  ;; If a recursive function calls itself on unknown data, roll back the
  ;; speculative output and emit one recursive definition. The private
  ;; marker distinguishes this particular function from nested recursion.
  (define (function t env)
    (define (body v recurse)
      (visit (cadddr t) (cons (cons (caddr t) v)
                              (if (cadr t) (cons (cons (cadr t) recurse) env) env))))
    (define share?
      (and (optimize-stage?) (pair? (cddddr t))
           (let ([sig (list-ref t 4)])
             (and (eq? (cadr sig) 'Num) (memq (caddr sig) '(Num Bool Text))
                  (null? (cadddr sig))))))
    ;; Only reuse completed pure calls. A closure owns its own cache, so
    ;; calls with different captured seeds cannot accidentally coincide.
    (define (self v)
      (if (and share? (int-literal? v))
          (let ([table (or (hashtable-ref (memo) self #f)
                           (let ([h (make-eqv-hashtable)])
                             (hashtable-set! (memo) self h) h))])
            (if (hashtable-contains? table v)
                (hashtable-ref table v #f)
                (let* ([r (body v self)]
                       [shared (if (and (unknown? r) (pair? (reify r))) (emit (reify r)) r)])
                  (hashtable-set! table v shared)
                  shared)))
          (unfold v)))
    (define (unfold v)
      (if (and (cadr t) (or (unknown? v)
                            (and (pair? v) (or (unknown? (car v)) (unknown? (cdr v))))))
          (let ([mark (list 'cycle)] [before bindings] [id serial])
            (guard (why
                    [(eq? why mark)
                     (set! bindings before)
                     (set! serial id)
                     (let* ([f (fresh "loop")] [x (fresh "arg")]
                            [call (lambda (a) (emit (list f (reify a))))]
                            [code (block (lambda () (body (unknown x) call)))])
                       (emit `((rec ,f (,x) ,code) ,(reify v))))])
              ;; A failed attempt must not leak names into the retry.
              (parameterize ([memo (make-eq-hashtable)] [facts (facts)])
                (body v (lambda (a) (raise mark))))))
          (body v self)))
    self)
  (define (visit term env)
    (set! fuel (- fuel 1))
    (when (negative? fuel)
      (error 'collapse "static evaluation limit reached (possibly dynamic recursion)"))
    (if (symbol? term) (lookup term env)
        (case (car term)
          [(quote) (cadr term)]
          [(prim) (primitive (visit (cadr term) env) '())]
          [(fun) (function term env)]
          [(app)
           (let* ([f (visit (cadr term) env)] [arg (visit (caddr term) env)])
             (unless (procedure? f) (error 'collapse "unknown function" f))
             (f arg))]
          [(if)
           (let ([p (visit (cadr term) env)])
             (if (unknown? p)
                 (let* ([test (reify p)]
                        [yes (branch test #t (caddr term) env)]
                        [no (branch test #f (cadddr term) env)])
                   (emit (list 'if test yes no)))
                 (visit (if p (caddr term) (cadddr term)) env)))]
          [else (error 'collapse "bad core form" term)])))
  (block (lambda ()
           (visit term (map (lambda (name) (cons name (unknown name)))
                            (union '(x) (map car initial-facts)))))))
