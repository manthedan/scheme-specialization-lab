;; Demand-driven closure over child observations. Inlining helpers on
;; the current constructor is acyclic. A call on a child requests a slot.
(define (discover-tree source)
  (define defs (struct-definitions source 1))
  (define slots (list (caar (last-pair defs))))
  (define (request! name)
    (unless (memq name slots) (set! slots (append slots (list name)))))
  (define (project op v)
    (case op
      [(pair? number?)
       (cond [(struct-number? v) (eq? op 'number?)]
             [(equal? v '#(fork)) (eq? op 'pair?)]
             [else (rec-reject "cannot inspect an unknown child directly" v)])]
      [(car cdr)
       (unless (equal? v '#(fork)) (rec-reject "unguarded tree projection" op))
       (if (eq? op 'car) '#(left) '#(right))]
      [else (rec-reject "unsupported tree observation" op)]))
  (define (one d root)
    (define (invoke f args)
      (let ([child (car args)] [name (car f)])
        (cond [(eq? child root)
               (when (eq? f d) (rec-reject "nondecreasing tree call" name))
               (one f root)]
              [(or (equal? child '#(left)) (equal? child '#(right)))
               (request! name)
               (list 'read (vector-ref child 0) name)]
              [else (rec-reject "expected a recursive call on a child" args)])))
    (struct-unfold defs d (list root) project invoke))
  (unless (for-all (lambda (d) (= 1 (length (cadr d)))) defs)
    (rec-reject "tree functions must be unary" source))
  (let close ([i 0] [leaves '()] [forks '()])
    (if (= i (length slots))
        (vector 'tree defs slots (reverse leaves) (reverse forks))
        (let* ([d (assq (list-ref slots i) defs)]
               [a (one d 'leaf)] [b (one d '#(fork))])
          (close (+ i 1) (cons a leaves) (cons b forks))))))

(define (tree-slots p) (vector-ref p 2))
(define (tree-forms p branch? fetch)
  (map (lambda (e) (struct-render e '((leaf . leaf)) fetch))
       (vector-ref p (if branch? 4 3))))
(define (tree-rule p branch?)
  (define (fetch side name)
    (let find ([ns (tree-slots p)] [s side])
      (if (eq? (car ns) name) (list 'car s) (find (cdr ns) (list 'cdr s)))))
  (let ([code (fold-right (lambda (t r) (list 'cons t r)) ''() (tree-forms p branch? fetch))])
    (if branch? `(lambda (left) (lambda (right) ,code)) `(lambda (leaf) ,code))))
(define (tree-program p)
  `(let ((tip ,(tree-rule p #f)) (join ,(tree-rule p #t)))
     (lambda (t)
       (car ((rec visit (v)
               (if (pair? v) (join (visit (car v)) (visit (cdr v))) (tip v))) t)))))

;; Persistent materialization. The plan, cached scalar tuples and links
;; are data. Compile the two combining closures once per build or edit.
(define on-tree-build (make-parameter (lambda (kind) (void))))
(define (tree-engine p)
  (define tip (guest-result (start (tree-rule p #f))))
  (define join (guest-result (start (tree-rule p #t))))
  (define memo (make-eq-hashtable))
  (define (branch a b)
    (let* ([partial (guest-result (apply-value join (vector-ref a 1) '()))]
           [tuple (guest-result (apply-value partial (vector-ref b 1) '()))])
      ((on-tree-build) 'branch)
      (vector 'branch tuple a b)))
  (define (build t)
    (cond
      [(exact-real? t)
       ((on-tree-build) 'leaf)
       (vector 'leaf (guest-result (apply-value tip t '())) t)]
      [(not (pair? t)) (error 'tree-build "expected a numeric leaf or pair" t)]
      [(eq? 'open (hashtable-ref memo t #f)) (error 'tree-build "cycle in input")]
      [(hashtable-ref memo t #f) => values]
      [else
       (hashtable-set! memo t 'open)
       (let ([node (branch (build (car t)) (build (cdr t)))])
         (hashtable-set! memo t node)
         node)]))
  (define (edit node path replacement)
    (if (null? path) (build replacement)
        (begin
          (unless (eq? 'branch (vector-ref node 0)) (error 'tree-update "path passes a leaf" path))
          (let ([a (vector-ref node 2)] [b (vector-ref node 3)])
            (case (car path)
              [(left) (branch (edit a (cdr path) replacement) b)]
              [(right) (branch a (edit b (cdr path) replacement))]
              [else (error 'tree-update "expected left or right" path)])))))
  edit)
(define (tree-build p tree) (vector p ((tree-engine p) #f '() tree)))
(define (tree-update view path replacement)
  (let ([p (vector-ref view 0)])
    (vector p ((tree-engine p) (vector-ref view 1) path replacement))))
(define (tree-answer view) (car (vector-ref (vector-ref view 1) 1)))
(define (tree-root view) (vector-ref view 1))

;; Interpret the same discovered equations over scalar abstract values.
;; Disable this component during scalar arithmetic to avoid self-entry.
(define (tree-summary-domain name p)
  (define slots (tree-slots p))
  (define (field side fn) (string->symbol (format "~a/~a" side fn)))
  (define tips (tree-forms p #f field))
  (define branches (tree-forms p #t field))
  (define (bind side vals) (map (lambda (fn v) (cons (field side fn) v)) slots vals))
  (define (combine a b)
    (and a b (let ([env (append (bind 'left a) (bind 'right b))])
               (map (lambda (e) (ai-eval e env)) branches))))
  (define (transfer op args data env)
    (parameterize ([current-domains (remp (lambda (d) (eq? name (domain-name d))) (current-domains))])
      (cond [(or (memq op '(integer random)) (and (eq? op 'literal) (exact-real? data)))
             (let ([rho (list (cons 'leaf (ai-transfer op args data env)))])
               (map (lambda (e) (ai-eval e rho)) tips))]
            [(eq? op 'cons) (combine (component (car args) name) (component (cadr args) name))]
            [else #f])))
  (make-domain name transfer
    (lambda (a b) (map ai-join a b))
    (lambda (a b) (map (lambda (x y) (ai-join x y #t)) a b)) ignore-guard))
