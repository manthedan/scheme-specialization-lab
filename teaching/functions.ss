;; Abstract a response function by its values at selected arguments. The
;; teacher proposes a decoder. No interpolation routine runs at test time.
(define (row-name i) (string->symbol (format "obs~d" i)))
(define (at-slot i state)
  (if (zero? i) (list 'car state) (at-slot (- i 1) (list 'cdr state))))
(define (state-list xs)
  (fold-right (lambda (x r) (list 'cons x r)) ''() xs))
(define (select-symbols poly names)
  (for-all (lambda (term) (for-all (lambda (x) (memq x names)) (car term))) poly))
(define (as-poly term names)
  (let ([p (choice-polynomial term)])
    (require-rule (select-symbols p names) "not a closed polynomial") p))
(define (equations-or-miss left right)
  (unless (equal? left right)
    (refuse "nonzero polynomial residual" (poly-code (p- left right) values))))

;; Verify that the decoder gives the supplied value at every chosen site.
;; Arbitrary old slots and the next item remain free indeterminates below.
(define (check-interpolant sites weights)
  (require-rule (and (pair? sites) (<= (length sites) 5) (= (length sites) (length weights))
                     (for-all exact-real? sites)) "bad probe set")
  (for-each
    (lambda (x i)
      (for-each (lambda (w j)
                  (let ([p (as-poly w '(z))])
                    (equations-or-miss (branch-subst p (list (cons 'z (pconst x))))
                                       (pconst (if (= i j) 1 0)))))
                weights (iota (length weights)))) sites (iota (length sites))))
(define (instantiate-function task lesson)
  (require-rule (= 5 (length lesson)) "bad function domain")
  (let* ([h (caar task)] [roles (cadr lesson)] [modes (caddr lesson)]
         [points (cadddr lesson)] [weights (list-ref lesson 4)] [width (length points)]
         [n (* (length modes) width)] [obs (map row-name (iota n))]
         [variables (append '(x z) obs)])
    (define (arguments m z)
      (let loop ([rs roles] [fixed m])
        (cond [(null? rs) '()]
              [(eq? 'number (car rs)) (cons z (loop (cdr rs) fixed))]
              [else (cons (car fixed) (loop (cdr rs) (cdr fixed)))])))
    (define (decode args pool)
      (require-rule (= (length args) (length roles)) "arity mismatch")
      (let* ([fixed (filter values-not-hole (map (lambda (r a) (if (eq? r 'number) 'hole a)) roles args))]
             [mode-tail (member fixed modes)]
             [z (cond [(memq 'number roles) => (lambda (tail) (list-ref args (- (length args) (length tail))))]
                      [else 0])])
        (require-rule mode-tail "query leaves mode partition")
        (let ([start (* width (- (length modes) (length mode-tail)))])
          (fold-left
            (lambda (out w i)
              (term+ out (term* (tsub w (list (cons 'z z))) (list-ref pool (+ start i)))))
            0 weights (iota width)))))
    (define (values-not-hole x) (not (eq? 'hole x)))
    (define (expand term)
      (cond [(not (pair? term)) term]
            [(eq? 'old (car term)) (decode (cdr term) obs)]
            [else (cons (car term) (map expand (cdr term)))]))
    (define (polynomial-case kind)
      (let* ([forms (map (lambda (m) (as-poly (expand (unfold-helper h kind (arguments m 'z))) variables))
                         modes)]
             [updates (apply append
                         (map (lambda (f)
                                (map (lambda (x)
                                       (branch-subst f (map (lambda (v) (cons v (if (eq? v 'z) (pconst x) (pvar v))))
                                                            variables))) points)) forms))]
             [codes (map (lambda (f) (poly-code f values)) updates)])
        (for-each (lambda (m f)
                    ;; The invariant is universal in z, including values
                    ;; never queried at a probe or seen in any example.
                    (equations-or-miss f (as-poly (decode (arguments m 'z) codes) variables)))
                  modes forms)
        codes))
    (require-rule (and (= (length roles) (length (cdadr h)))
                       (for-all (lambda (r) (memq r '(number mode))) roles)
                       (<= (length (filter (lambda (r) (eq? r 'number)) roles)) 1)
                       (pair? modes) (<= n 32)
                       (for-all (lambda (m)
                                  (and (= (length m) (length (filter (lambda (r) (eq? r 'mode)) roles)))
                                       (for-all literal? m))) modes))
                  "incompatible domains")
    (check-interpolant points weights)
    (for-each (lambda (args) (decode args obs)) (cdr task))
    (if (null? roles)
        ;; With no varying argument, F itself is a complete observation.
        ;; Use the identity law directly, even for min, max or conditionals.
        (let* ([base (guard (e [(and (discovery-miss? e)
                                     (equal? "partial empty constructor" (condition-message e))) #f])
                       (demand-number (unfold-helper h 'empty '())))]
               [single (unfold-helper h 'one '())] [many (unfold-helper h 'more '())])
          (define (replace t)
            (cond [(equal? t '(old)) 'state]
                  [(pair? t) (cons (car t) (map replace (cdr t)))]
                  [else (require-rule (or (literal? t) (eq? 'x t)) "bad scalar leaf") t]))
          (require-rule (and (= n 1) (equal? (decode '() '(state)) 'state)
                             (or (exact-real? base) (and (not base) (not (has-name? 'old single)))))
                        "need a total singleton and the identity decoder")
          (emit-client task base (if (equal? single many) (replace many)
                                     (list 'if '(null? (cdr zs)) (replace single) (replace many)))
                       (if base 'state '(if state state (fail 'empty-suffix)))))
        (let* ([base (polynomial-case 'empty)] [single (polynomial-case 'one)] [many (polynomial-case 'more)]
               [slots (map (lambda (i) (at-slot i 'state)) (iota n))]
               [bindings (map list obs slots)]
               [lookup (decode (map (lambda (r a i) (if (eq? 'mode r) a (slot-name i)))
                                    roles (cadr task) (iota (length roles))) slots)])
          (require-rule (for-all (lambda (args)
                                   (equal? lookup
                                     (decode (map (lambda (r a i) (if (eq? 'mode r) a (slot-name i)))
                                                  roles args (iota (length roles))) slots)))
                                 (cdr task)) "incompatible client readouts")
          (emit-client task (state-list base)
                       (list 'let bindings
                             (if (equal? single many) (state-list many)
                                 (list 'if '(null? (cdr zs)) (state-list single) (state-list many))))
                       lookup)))))
