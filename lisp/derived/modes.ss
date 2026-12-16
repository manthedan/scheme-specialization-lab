;; A state is (definition . literal-arguments). Close the set of demanded
;; states under symbolic execution on every constructor. Only children
;; (or smaller suffix pairs) may cause transitions, so each slot in the
;; product is available before use. The limit bounds compiler work.
(define (mode-product defs cases project-call)
  (define slots '())
  (define budget 4096)
  (define (intern! key)
    (cond [(member key slots) => (lambda (t) (- (length slots) (length t)))]
          [else
           (derive-require (< (length slots) 16) "unbounded mode space")
           (set! slots (append slots (list key)))
           (- (length slots) 1)]))
  (define (equation key case-id)
    (define (unfold d roots modes project classify)
      (define (invoke f args)
        (let* ([n (length roots)] [more (list-tail args n)] [child (classify (list-head args n))])
          (derive-require (for-all (lambda (v) (or (boolean? v) (exact-real? v))) more)
                          "nonliteral control argument")
          (if child
              (append '(read) child (list (intern! (cons (car f) more))))
              (begin
                (derive-require (not (eq? d f)) "same-node recursion")
                (unfold f roots more project classify)))))
      (set! budget (sub1 budget))
      (derive-require (>= budget 0) "excessive helper expansion")
      (struct-unfold defs d (append roots modes) project invoke))
    (project-call case-id
      (lambda (roots project classify)
        (unfold (assq (car key) defs) roots (cdr key) project classify))))
  (intern! (list (caar (last-pair defs))))
  (let close ([i 0] [rows '()])
    (if (= i (length slots))
        (cons slots (apply map list (reverse rows)))
        (let ([row (map (lambda (c) (equation (list-ref slots i) c)) cases)])
          (close (add1 i) (cons row rows))))))

;; All components are demanded. If a slot expression also appears
;; inside another slot, computing it once shares the recursive result.
(define (mode-tuple terms)
  (define (replace tree target value)
    (cond [(equal? tree target) value] [(not (pair? tree)) tree]
          [else (cons (car tree) (map (lambda (t) (replace t target value)) (cdr tree)))]))
  (let loop ([i 0] [terms terms] [bindings '()])
    (if (= i (length terms))
        (if (null? bindings) (derive-tuple terms)
            `(let ,(reverse bindings) ,(derive-tuple terms)))
        (let* ([t (list-ref terms i)] [name (slot-name i)]
               [rest (map (lambda (e) (replace e t name)) terms)])
          (if (and (pair? t) (exists (lambda (e j) (and (not (= i j)) (index-occurs? name e)))
                                     rest (iota (length terms))))
              (loop (add1 i) rest (cons (list name t) bindings))
              (loop (add1 i) terms bindings))))))

(define (derive-mode-tree defs)
  (define (on-case root use)
    (define (project op arg)
      (derive-require (eq? root arg) "expected tree root")
      (case op
        [(number?) (eq? root 'leaf)] [(pair?) (not (eq? root 'leaf))]
        [(car cdr) (derive-require (not (eq? root 'leaf)) "unguarded tree access")
                   (if (eq? op 'car) '#(left) '#(right))]
        [else (rec-reject "unsupported tree projection" op)]))
    (define (classify vs)
      (let ([t (car vs)])
        (cond [(eq? t root) #f] [(equal? t '#(left)) '(left)] [(equal? t '#(right)) '(right)]
              [else (rec-reject "not a child" t)])))
    (use (list root) project classify))
  (derive-require (exists (lambda (d) (> (length (cadr d)) 1)) defs) "no tree modes")
  (let* ([product (mode-product defs '(leaf #(fork)) on-case)]
         [render (lambda (eqs)
                   (mode-tuple (map (lambda (e) (struct-render e '((leaf . node)) derive-slot)) eqs)))])
    (derive-require (> (length (car product)) 1) "no child calls")
    ;; Share a constructor's entire tuple when it is independent of the leaf.
    (let* ([tip (render (cadr product))] [fixed? (not (index-occurs? 'node tip))])
      (derived-plan 'tree-modes defs product
        `(lambda (tree)
           (let ,(if fixed? (list (list 'tip tip)) '())
             (car ((rec visit (node)
                     (if (number? node) ,(if fixed? 'tip tip)
                         (let ((left (visit (car node))) (right (visit (cdr node))))
                           ,(render (caddr product))))) tree))))))))

(define (derive-mode-grid defs)
  (define (on-case live use)
    (define (project op v)
      (derive-require (and (vector? v) (= 2 (vector-length v))) "expected grid suffix")
      (let* ([k (vector-ref v 0)] [d (vector-ref v 1)] [full? (list-ref live k)])
        (derive-require (= d 0) "lookahead beyond head")
        (case op
          [(pair?) full?] [(null?) (not full?)]
          [(length) (if full? (if (= k 0) 'i 'j) 0)]
          [(car cdr)
           (derive-require full? "unguarded grid projection")
           (if (eq? op 'car) (if (= k 0) 'x 'y) (vector k 1))]
          [else (rec-reject "unsupported grid observation" op)])))
    (define (classify vs)
      (derive-require (for-all (lambda (v k) (and (vector? v) (= (vector-ref v 0) k))) vs '(0 1))
                      "changed list origin")
      (let ([d (map (lambda (v) (vector-ref v 1)) vs)])
        (and (not (equal? d '(0 0))) d)))
    (use '(#(0 0) #(1 0)) project classify))
  (derive-require (and (> (length defs) 1) (for-all (lambda (n) (>= n 2)) (derive-signature defs)))
                  "expected binary grid family")
  (let ([product (mode-product defs '((#f #f) (#f #t) (#t #f) (#t #t)) on-case)])
    (define (cell i)
      (define (fetch dx dy k)
        (derive-slot (cond [(zero? dx) '(car (cdr rest))]
                           [(zero? dy) '(car above)] [else '(car (cdr above))]) k))
      (mode-tuple (map (lambda (e) (struct-render e '((x . x) (y car ys) (i . i) (j . j)) fetch))
                         (list-ref product (+ i 1)))))
    (define (row full?)
      `((rec walk (ys)
          (lambda (above)
            (if (null? ys) (cons 0 (cons ,(cell (if full? 2 0)) '()))
                (let ((rest (walk (cdr ys) ,(if full? '(cdr above) ''())))
                      (j (+ 1 (car rest))))
                  (cons j (cons ,(cell (if full? 3 1)) (cdr rest)))))))
        columns ,(if full? '(cdr prev) ''())))
    (derive-require (> (length (car product)) 1) "no grid product")
    (derived-plan 'grid-modes defs product
      `(lambda (input) (lambda (columns)
         (let ((result
                 ((rec visit (xs)
                    (if (null? xs)
                        (let ((i 0)) (cons i (cdr ,(row #f))))
                        (let ((prev (visit (cdr xs))) (i (+ 1 (car prev))) (x (car xs)))
                          (cons i (cdr ,(row #t)))))) input)))
           (car (car (cdr result)))))))))
