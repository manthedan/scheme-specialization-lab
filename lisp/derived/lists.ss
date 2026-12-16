;; Evaluate a list constructor with residual scalars and opaque tails.
;; No user identifiers are copied into generated code. Consumers decide
;; which expressions over the residual symbols are legal in each slot.
(define (derive-unfold defs d args call observe)
  (define fuel 4096)
  (define (visit e env)
    (define (sub t) (visit t env))
    (set! fuel (sub1 fuel))
    (derive-require (>= fuel 0) "list equation too large")
    (cond [(symbol? e)
           (cond [(assq e env) => cdr] [else (rec-reject "unbound list variable" e)])]
          [(not (pair? e)) e]
          [(eq? (car e) 'let)
           (visit (caddr e)
             (fold-left (lambda (rho b)
                          (derive-require (not (or (assq (car b) defs) (eq? (car b) 'length)))
                                          "binding shadows a function")
                          (cons (cons (car b) (visit (cadr b) rho)) rho))
                        env (cadr e)))]
          [(eq? (car e) 'if)
           (derive-require (= (length e) 4) "conditional arity")
           (let ([test (sub (cadr e))])
             (if (boolean? test) (sub (if test (caddr e) (cadddr e)))
                 (let ([yes (sub (caddr e))] [no (sub (cadddr e))])
                   (if (and (boolean? yes) (eq? yes no)) yes (list 'if test yes no)))))]
          [(memq (car e) '(null? pair? car cdr length))
           (derive-require (= (length e) 2) "projection arity")
           (observe (car e) (sub (cadr e)))]
          [(memq (car e) '(+ - * min max < = cons))
           (derive-require (= (length e) 3) "operator arity")
           (cons (car e) (map sub (cdr e)))]
          [else
           (let ([f (assq (car e) defs)])
             (derive-require (and f (memq d (memq f defs)) (= (length (cadr f)) (length (cdr e))))
                             "unknown or forward call")
             (call f (map sub (cdr e))))]))
  (visit (caddr d) (map cons (cadr d) args)))
(define (derive-project op v)
  (derive-require (or (equal? v '#(nil)) (equal? v '#(xs))) "expected list constructor")
  (case op
    [(null?) (equal? v '#(nil))] [(pair?) (equal? v '#(xs))]
    [else
     (derive-require (equal? v '#(xs)) "empty projection")
     (case op [(car) 'item] [(cdr) '#(tail)] [else (rec-reject "unexpected length" v)])]))
(define (local-term? e vars)
  (cond [(symbol? e) (memq e vars)]
        [(pair? e) (and (memq (car e) '(+ - * min max = < if))
                        (for-all (lambda (arg) (local-term? arg vars)) (cdr e)))]
        [else (or (boolean? e) (exact-real? e))]))
;; Factor f(z) into slope*z + offset. Coefficients may depend on any
;; permitted local values, including conditional expressions.
(define (derive-linear e z vars)
  (define (go e)
    (cond [(eq? z e) '(1 0)]
          [(local-term? e vars) (list 0 e)]
          [(and (pair? e) (memq (car e) '(+ - *)))
           (let ([a (go (cadr e))] [b (go (caddr e))])
             (case (car e)
               [(+) (map term+ a b)]
               [(-) (map (lambda (x y) (term+ x (term* -1 y))) a b)]
               [else
                (derive-require (or (equal? 0 (car a)) (equal? 0 (car b))) "nonlinear product")
                (list (term+ (term* (car a) (cadr b)) (term* (cadr a) (car b)))
                      (term* (cadr a) (cadr b)))]))]
          [else (rec-reject "not an affine expression" e)]))
  (go e))

;; Abstract a list transformer by its action on an arbitrary prefix
;; element and on the empty suffix. All calls propagate the same arguments.
;; Its action on L is map(z -> a*z+b,L) followed by a fixed suffix.
(define (builder-law defs d)
  (define params (map slot-name (iota (- (length (cadr d)) 1))))
  (define (unfold root)
    (derive-unfold defs d (cons root params)
      (lambda (f args)
        (derive-require (and (eq? f d) (equal? args (cons '#(tail) params))) "nonuniform list map")
        'rest)
      derive-project))
  (define (suffix t)
    (cond [(equal? t '#(nil)) '()]
          [(and (derive-form? t 'cons 2) (local-term? (cadr t) params))
           (cons (cadr t) (suffix (caddr t)))]
          [else (rec-reject "expected fixed suffix" t)]))
  (let ([step (unfold '#(xs))] [base (unfold '#(nil))])
    (derive-require (and (derive-form? step 'cons 2) (eq? 'rest (caddr step))) "not an elementwise map")
    (list params (derive-linear (cadr step) 'item params) (suffix base))))

(define (derive-builder defs)
  (define worker (car (last-pair defs)))
  (define (unfold root)
    (derive-unfold defs worker (list root)
      (lambda (f args)
        (if (eq? f worker)
            (begin (derive-require (equal? args '(#(tail))) "expected tail recursion") 'rest)
            (cons 'transform args)))
      derive-project))
  (derive-require (= 2 (length defs)) "expected a transformer and a fold")
  (let* ([law (builder-law defs (car defs))] [step (unfold '#(xs))]
         [affine? (not (equal? (cadr law) '(1 0)))] [append? (pair? (caddr law))])
    (define (apply-law a b z) (term+ (term* a z) b))
    (define (emit t a b end)
      (cond [(eq? t 'rest)
             `(walk (cdr xs) ,@(if affine? (list a b) '()) ,@(if append? (list end) '()))]
            [(and (derive-form? t 'if 3) (local-term? (cadr t) '(item)))
             `(if ,(cadr t) ,(emit (caddr t) a b end) ,(emit (cadddr t) a b end))]
            [(and (derive-form? t 'cons 2) (local-term? (cadr t) '(item)))
             `(cons ,(apply-law a b (cadr t)) ,(emit (caddr t) a b end))]
            [(and (pair? t) (eq? (car t) 'transform)
                  (for-all (lambda (e) (local-term? e '(item))) (cddr t)))
             (let* ([env (map cons (car law) (cddr t))]
                    [inst (lambda (x) (derive-subst x env))]
                    [coeff (map inst (cadr law))])
               (emit (cadr t) (term* a (car coeff)) (apply-law a b (cadr coeff))
                     (fold-right (lambda (x tail) (list 'cons (apply-law a b (inst x)) tail))
                                 end (caddr law))))]
            [else (rec-reject "expected a single list hole" t)]))
    (derive-require (and (equal? (unfold '#(nil)) '#(nil)) (index-occurs? 'transform step))
                    "expected empty seed and transformed tail")
    (let* ([result (emit step (if affine? 'scale 1) (if affine? 'shift 0) (if append? 'end ''()))]
           [args (append (if affine? '(scale shift) '()) (if append? '(end) '()))]
           [body `(if (null? xs) ,(if append? 'end ''()) (let ((item (car xs))) ,result))])
      (derived-plan 'list-builder defs (list law step)
        `(lambda (input)
           ((rec walk (xs) ,(fold-right (lambda (v e) `(lambda (,v) ,e)) body args))
            input ,@(if affine? '(1 0) '()) ,@(if append? '('()) '())))))))
