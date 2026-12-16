;; Bottom-up tree automata. A component is a set of reachable states.
;; Missing children stand for all states. Cyclic literals are not trees.
(define (tree-domain-for name states leaf transition query)
  (define (combine a b)
    (apply union (map (lambda (l) (map (lambda (r) (transition l r)) b)) a)))
  (define (classify root)
    (define memo (make-eq-hashtable))
    (define (walk x)
      (cond [(not (pair? x)) (list (leaf x))]
            [(hashtable-ref memo x #f) => values]
            [else
             (hashtable-set! memo x 'cycle)
             (let* ([l (walk (car x))] [r (walk (cdr x))]
                    [v (if (or (eq? l 'cycle) (eq? r 'cycle)) 'cycle (combine l r))])
               (hashtable-set! memo x v)
               v)]))
    (let ([result (walk root)]) (and (pair? result) result)))
  (define (join a b) (filter (lambda (s) (or (memq s a) (memq s b))) states))
  (define (transfer op args data env)
    (define (r a) (or (component a name) states))
    (cond
      [(and (eq? op 'states) (eq? (car data) name))
       (unless (and (pair? (cdr data)) (for-all (lambda (s) (memq s states)) (cdr data)))
         (error 'states "invalid tree states" data))
       (join '() (cdr data))]
      [(eq? op 'literal) (classify data)]
      [(eq? op 'cons) (combine (r (car args)) (r (cadr args)))]
      [(and (pair? args) (query op))
       (let ([test (query op)] [qs (r (car args))])
         (cond [(for-all test qs) (make-proof #t)] [(not (exists test qs)) (make-proof #f)]
               [else #f]))]
      [else #f]))
  (make-domain name transfer join join ignore-guard))

(define tree-domain
  (tree-domain-for 'tree '(nil odd even improper atom)
    (lambda (v) (if (null? v) 'nil 'atom))
    (lambda (a b) (case b [(nil even) 'odd] [(odd) 'even] [else 'improper]))
    (lambda (op)
      (case op
        [(pair?) (lambda (s) (memq s '(odd even improper)))]
        [(null?) (lambda (s) (eq? s 'nil))]
        [(list?) (lambda (s) (memq s '(nil even odd)))]
        [(even-list?) (lambda (s) (memq s '(nil even)))]
        [else #f]))))

;; Shape = #(kind identity reachable-pairs topology children). Identity is
;; tracked separately from contents. Concrete quoted graphs may have cycles.
(define pair-identities (make-weak-eq-hashtable))
(define (pair-id p)
  (or (hashtable-ref pair-identities p #f)
      (let ([id (gensym "cell")]) (hashtable-set! pair-identities p id) id)))
(define atom-shape '#(atom #f () tree #f))
(define (graph-shape root)
  (if (not (pair? root)) atom-shape
      (let ([colors (make-eq-hashtable)] [nodes '()] [kind 'tree])
        (define (visit x)
          (when (pair? x)
            (case (hashtable-ref colors x #f)
              [(open) (set! kind 'cycle)]
              [(closed) (when (eq? kind 'tree) (set! kind 'dag))]
              [else
               (set! nodes (cons (pair-id x) nodes))
               (hashtable-set! colors x 'open)
               (visit (car x)) (visit (cdr x))
               (hashtable-set! colors x 'closed)])))
        (visit root)
        (vector 'pair (pair-id root) nodes kind #f))))
(define (shape-kind s) (vector-ref s 3))
(define (shape-cons a b)
  (let* ([id (gensym "cell")] [l (component a 'shape)] [r (component b 'shape)]
         [ls (and l (vector-ref l 2))] [rs (and r (vector-ref r 2))]
         [reach (and ls rs (cons id (union ls rs)))]
         [k (cond [(or (and l (eq? (shape-kind l) 'cycle))
                       (and r (eq? (shape-kind r) 'cycle))) 'cycle]
                  [(not reach) 'unknown]
                  [(or (eq? (shape-kind l) 'dag) (eq? (shape-kind r) 'dag)
                       (exists (lambda (v) (memq v rs)) ls)) 'dag]
                  [else 'tree])])
    (vector 'pair id reach k (cons a b))))
(define (shape-join a b)
  (cond [(equal? a b) a]
        [(eq? (vector-ref a 0) (vector-ref b 0))
         (vector (vector-ref a 0) #f #f
                 (if (eq? (shape-kind a) (shape-kind b)) (shape-kind a) 'unknown) #f)]
        [else #f]))
(define shape-domain
  (simple-domain 'shape
    (lambda (op args data env)
      (define (s i) (component (list-ref args i) 'shape))
      (case op
        [(shape)
         (cond [(equal? data '(atom tree)) atom-shape]
               [(and (= 2 (length data)) (eq? 'pair (car data)) (memq (cadr data) '(tree dag cycle)))
                (vector 'pair #f #f (cadr data) #f)]
               [else (error 'shape "invalid topology" data)])]
        [(literal) (graph-shape data)]
        [(cons) (shape-cons (car args) (cadr args))]
        [(random integer text input clock read-file string-append + - * parse) atom-shape]
        [(eq?)
         (and (s 0) (s 1)
              (let ([a (vector-ref (s 0) 1)] [b (vector-ref (s 1) 1)])
                (and a b (make-proof (eq? a b)))))]
        [(pair?) (and (s 0) (make-proof (eq? (vector-ref (s 0) 0) 'pair)))]
        [(shared? cyclic?)
         (and (s 0) (not (eq? (shape-kind (s 0)) 'unknown))
              (make-proof (if (eq? op 'cyclic?) (eq? (shape-kind (s 0)) 'cycle)
                              (not (eq? (shape-kind (s 0)) 'tree)))))]
        [else #f]))
    shape-join))
