;; A plan is just data. Slot k denotes sum_i B_k(i,x_i), numbered from 0.
;; Readout and update terms are ordinary Lisp over the slots and 'item.
(define (summary-basis p) (vector-ref p 2))
(define (summary-updates p) (vector-ref p 3))
(define (summary-query p) (vector-ref p 4))
(define (slot-name k) (string->symbol (format "s~a" k)))
(define (summary-slots p) (map slot-name (iota (length (summary-basis p)))))
(define (summary-empty p)
  (if (eq? (vector-ref p 0) 'cons-summary) (map (lambda (_) 0) (summary-basis p)) (vector-ref p 5)))
(define (term+ a b)
  (cond [(equal? a 0) b] [(equal? b 0) a] [else (list '+ a b)]))
(define (term* a b)
  (cond [(or (equal? a 0) (equal? b 0)) 0]
        [(equal? a 1) b] [(equal? b 1) a] [else (list '* a b)]))
(define (poly-code p resolve)
  (fold-right
    (lambda (t rest) (term+ (term* (cdr t) (fold-right term* 1 (map resolve (car t)))) rest))
    0 p))
(define (shift-index p)
  (fold-left
    (lambda (result t)
      (p+ result
          (fold-left (lambda (a v)
                       (p* a (if (eq? v 'index) (p+ (pvar v) (pconst 1)) (pvar v))))
                     (pconst (cdr t)) (car t))))
    '() p))

(define (incrementalize expr update)
  (unless (eq? update 'cons) (error 'incrementalize "expected cons" update))
  (let ([p (if (recursive-source? expr) (discover-recursive-summary expr)
               (discover-summary expr update))])
    (unless (verified-updates? p) (error 'incrementalize "invalid update invariant" p))
    p))

(define (discover-summary expr update)
  (define rows '())
  (define coefficients '())
  (define nonempty #f)
  (define (reject x) (error 'incrementalize "outside the exact aggregate fragment" x))
  (define (bounded p)
    (unless (and (<= (length p) 96) (for-all (lambda (t) (<= (length (car t)) 12)) p))
      (error 'incrementalize "polynomial exceeds discovery budget"))
    p)
  ;; Reduce against earlier pivots. If a remainder survives, it is an
  ;; observation the current summary cannot express. Give it a new slot.
  (define (observe p)
    (let loop ([q p] [bs rows] [k 0] [code 0])
      (cond
        [(null? q) code]
        [(null? bs)
         (when (>= k 64) (error 'incrementalize "summary exceeds 64 coordinates"))
         (let ([c (if (null? (cdr q)) (cdar q) 1)])
           (set! rows (append rows (list (pscale (/ 1 c) q))))
           (term+ code (term* c (slot-name k))))]
        [else
         (let* ([b (car bs)] [t (assoc (caar b) q)] [c (if t (/ (cdr t) (cdar b)) 0)])
           (loop (p- q (pscale c b)) (cdr bs) (+ k 1)
                 (term+ code (term* c (slot-name k)))))])))
  (define (binder! v)
    (unless (and (binder? v) (not (eq? v 'xs))) (reject v)))
  ;; A mapped value is polynomial in index, item and previously computed
  ;; whole-list quantities. The latter are constant across the traversal.
  (define (integrand e local env)
    (define (walk a) (integrand a local env))
    (cond
      [(exact-real? e) (pconst e)]
      [(symbol? e)
       (cond [(assq e local) => cdr] [(assq e env) => (lambda (b) (pvar (cdr b)))]
             [else (reject e)])]
      [(not (and (pair? e) (list? e))) (reject e)]
      [(and (eq? (car e) 'square) (= (length e) 2))
       (let ([p (walk (cadr e))]) (bounded (p* p p)))]
      [(and (memq (car e) '(+ - *)) (= (length e) 3))
       (bounded ((case (car e) [(+) p+] [(-) p-] [(*) p*]) (walk (cadr e)) (walk (caddr e))))]
      [else (reject e)]))
  (define (mapped source env)
    (cond
      [(eq? source 'xs) (pvar 'item)]
      [(and (list? source) (= (length source) 3) (memq (car source) '(map map-indexed))
            (eq? 'xs (caddr source)))
       (let* ([f (cadr source)] [vars (if (eq? (car source) 'map) '(item) '(index item))])
         (unless (and (list? f) (= (length f) 3) (eq? (car f) 'lambda) (list? (cadr f))
                      (= (length (cadr f)) (length vars) (length (union (cadr f)))))
           (reject source))
         (for-each binder! (cadr f))
         (integrand (caddr f) (map cons (cadr f) (map pvar vars)) env))]
      [else (reject source)]))
  ;; Group by factors independent of i and x_i before requesting slots.
  ;; Keeping a linear combination together can save many coordinates.
  (define (aggregate p)
    (define (group groups t)
      (let* ([key (filter gensym? (car t))] [old (assoc key groups)]
             [part (poly-term (remp gensym? (car t)) (cdr t))])
        (if old (cons (cons key (p+ (cdr old) part)) (remq old groups))
            (cons (cons key part) groups))))
    (fold-left
      (lambda (code g)
        (term+ code (term* (fold-right term* 1 (map (lambda (v) (lookup v coefficients)) (car g)))
                           (observe (cdr g)))))
      0 (fold-left group '() p)))
  (define (query e env)
    (define (sub x) (query x env))
    (cond
      [(exact-real? e) e]
      [(symbol? e) (if (assq e env) (lookup (lookup e env) coefficients) (reject e))]
      [(not (and (pair? e) (list? e))) (reject e)]
      [(and (eq? (car e) 'let) (= (length e) 3) (list? (cadr e)))
       (let loop ([bs (cadr e)] [env env])
         (if (null? bs) (query (caddr e) env)
             (let ([b (car bs)] [v (gensym "parameter")])
               (unless (and (list? b) (= 2 (length b))) (reject b))
               (binder! (car b))
               (let ([code (query (cadr b) env)])
                 (set! coefficients (cons (cons v code) coefficients))
                 (loop (cdr bs) (cons (cons (car b) v) env))))))]
      [(equal? e '(length xs)) (observe (pconst 1))]
      [(and (memq (car e) '(sum mean)) (= (length e) 2))
       (let ([s (aggregate (mapped (cadr e) env))])
         (if (eq? (car e) 'sum) s
             (begin (set! nonempty (observe (pconst 1))) (list '/ s nonempty))))]
      [(and (memq (car e) '(+ - *)) (= (length e) 3))
       (let* ([a (sub (cadr e))] [b (sub (caddr e))]) (list (car e) a b))]
      [(and (eq? (car e) 'square) (= (length e) 2))
       (let ([x (sub (cadr e))]) (term* x x))]
      [else (reject e)]))
  (unless (eq? update 'cons) (error 'incrementalize "expected cons" update))
  (let ([readout (query expr '())])
    ;; B(cons a xs) = B(0,a) + B(xs) + sum_i (B(i+1,x_i)-B(i,x_i)).
    ;; Process newly discovered differences too. Each difference lowers
    ;; index degree. Row reduction is over the exact rationals.
    (let close ([k 0] [updates '()])
      (if (= k (length rows))
          (vector 'cons-summary expr rows (reverse updates)
                  (if nonempty `(if (= ,nonempty 0) (fail 'empty-mean) ,readout) readout))
          (let* ([p (list-ref rows k)]
                 [head (poly-code p (lambda (v) (if (eq? v 'index) 0 'item)))]
                 [delta (observe (bounded (p- (shift-index p) p)))])
            (close (+ k 1) (cons (term+ head (term+ (slot-name k) delta)) updates)))))))

;; The generated code has no reference to the input list. All right hand
;; sides read the old slots, so the update is simultaneous and immutable.
(define (summary-body p body)
  (let loop ([names (summary-slots p)] [cursor 'state] [bs '()])
    (if (null? names) (list 'let (reverse bs) body)
        (loop (cdr names) (list 'cdr cursor) (cons (list (car names) (list 'car cursor)) bs)))))
(define (summary-step-source p)
  `(lambda (item) (lambda (state)
     ,(summary-body p (fold-right (lambda (a b) (list 'cons a b)) ''() (summary-updates p))))))
(define (summary-read-source p)
  `(lambda (state) ,(summary-body p (summary-query p))))
(define (summary-push p item state)
  (unless (exact-real? item) (error 'summary-push "expected an exact rational" item))
  (guest-result (guest-call (summary-step-source p) item state)))
(define (summary-read p state)
  (guest-result (guest-call (summary-read-source p) state)))
(define (summarize p xs)
  (fold-right (lambda (x s) (summary-push p x s)) (summary-empty p) xs))

;; Lift the synthesized update over the same product used for scalar code.
;; A domain element is a tuple of abstract numbers. It need not determine
;; the list, its length, or even the exact values of all the coordinates.
(define (summary-domain name p)
  (define slots (summary-slots p))
  (define (empty) (map ai-literal (summary-empty p)))
  (define (push head old)
    (let ([env (cons (cons 'item head) (map cons slots old))])
      (map (lambda (e) (ai-eval e env)) (summary-updates p))))
  (define (transfer op args data env)
    (case op
      [(literal)
       (and (list? data) (for-all exact-real? data)
            (fold-right (lambda (x s) (push (ai-literal x) s)) (empty) data))]
      [(cons)
       (let ([head (car args)] [tail (component (cadr args) name)])
         (and tail (or (and (ai-known? head) (exact-real? (ai-constant head)))
                       (component head 'interval) (component head 'congruence)
                       (component head 'symbolic) (component head 'polynomial)
                       (component head 'polyhedra))
              (push head tail)))]
      [else #f]))
  (make-domain name transfer
    (lambda (a b) (map ai-join a b))
    (lambda (a b) (map (lambda (x y) (ai-join x y #t)) a b))
    ignore-guard))
(define (summary-fact p slots)
  (if slots (ai-eval (summary-query p) (map cons (summary-slots p) slots)) '()))

;; Specialize an aggregate at a list-producing expression. If its answer
;; is invariant, the ordinary stage still visits the producer for effects.
;; Otherwise leave the executable batch query intact.
(define (specialize-summary p producer . inputs)
  (let ([name (gensym "summary")] [specs (if (null? inputs) '() (car inputs))])
    (using-domains (cons (summary-domain name p) (current-domains))
      (lambda ()
        (let* ([lst (analyze producer specs)]
               [answer (summary-fact p (component lst name))])
          (if (ai-known? answer)
              (collapse-under `(let ((unused ,producer)) ,(ai-constant answer)) specs)
              (list (summary-original-source p) producer)))))))
