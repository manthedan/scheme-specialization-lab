(load "lisp/derived/relations.ss")
(load "lisp/derived/layout.ss")
(load "lisp/derived/group-code.ss")
(load "lisp/derived/simulation.ss")

;; Prove which origin can stand for its peers under EVERY continuation.
;; Equal current keys stay equal. Ages increase together, preserving
;; their difference. Partition by sign of an arbitrary future key.
(define (group-signs expr key-sign)
  (define (go t) (group-signs t key-sign))
  (define (sign x) (cond [(negative? x) -1] [(positive? x) 1] [else 0]))
  (cond [(eq? expr 'h) (list key-sign)]
        [(exact-real? expr) (list (sign expr))]
        [else
         (let ([a (go (cadr expr))] [b (go (caddr expr))])
           (define (combine x y)
             (case (car expr)
               [(+ -) (let ([z (if (eq? (car expr) '-) (- y) y)])
                        (if (= (* x z) -1) '(-1 0 1) (list (sign (+ x z)))))]
               [else (list (sign (perform (car expr) (list x y))))]))
           (filter (lambda (r)
                     (exists (lambda (x) (exists (lambda (y) (memv r (combine x y))) b)) a))
                   '(-1 0 1)))]))

(define (group-summary op a b)
  ;; For max the measured observation is max(0,score), analogously
  ;; for min. A slope pointing away from the objective is harmless
  ;; when the whole ray is absorbed by the reducer's zero seed.
  (define (dominates? older?)
    (let ([dir (if (eq? op 'max) 1 -1)])
      (for-all
        (lambda (s)
          (for-all (lambda (slope)
                     (or (>= (* dir slope (if older? 1 -1)) 0)
                         (and (< (* dir slope) 0)
                              (for-all (lambda (intercept) (<= (* dir intercept) 0))
                                       (group-signs b s)))))
                   (group-signs a s)))
        '(-1 0 1))))
  (cond [(eq? op '+) (if (equal? a 0) 'count 'moments)]
        [(equal? a 0) 'constant]
        [(dominates? #t) 'earliest]
        [(dominates? #f) 'latest]
        [else 'bounds]))

(define (group-analysis defs)
  (segment-equation defs
    (lambda (op seed distance next term)
      (let* ([factor (rel-factor next)] [selector (car factor)] [arg (cadr factor)]
             [fixed? (exact-real? seed)]
             [reward (rel-replace term next 'h)])
        (derive-require (and (or fixed? (equal? seed arg))
                             (rel-number? reward '(h distance))) "unsupported initial key or observation")
        (let* ([transfer (rel-transfer selector fixed?)]
               [coeffs (derive-linear reward 'distance '(h))]
               [a (car coeffs)] [b (term+ (term* a (or distance 0)) (cadr coeffs))]
               [initial (derive-subst next (list (cons 'z seed)))]
               [layouts (layout-options (cadr transfer))])
          (list (list 'selector selector) (list 'reachable (car transfer))
                (list 'initial initial) (list 'transfer (cadr transfer))
                (list 'reward (list op a b)) (list 'summary (group-summary op a b))
                (list 'layouts layouts)))))))
(define (derive-groups defs)
  (let* ([proof (group-analysis defs)]
         [layout (find (lambda (s) (eq? (cadr s) 'linear)) (cadr (assq 'layouts proof)))])
    (derive-require layout "no amortized linear representation")
    (derived-plan 'grouped-scan defs (cons (list 'selected (car layout)) proof)
                  (group-program proof layout))))
