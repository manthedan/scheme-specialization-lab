;; Unfold on successively deeper constructor partitions. Class h means
;; length >= h, the other classes are exact. Never assume a guard that
;; was not discharged by the partition.
(define (life-equations defs h)
  (define (cell a b)
    (define (observe op v)
      (derive-require (and (vector? v) (= 2 (vector-length v))) "expected an input cursor")
      (let* ([r (vector-ref v 0)] [d (vector-ref v 1)] [n (if (eq? r 'a) a b)]
             [size (if (eq? r 'a) 'i 'j)])
        (case op
          [(length) (cond [(< n h) (- n d)] [(zero? d) size] [else (list '- size d)])]
          [(null? pair?)
           (derive-require (< d h) "split the next constructor")
           (if (eq? op 'pair?) (< d n) (= d n))]
          [(car cdr)
           (derive-require (< d n) "unguarded projection")
           (if (eq? op 'cdr) (vector r (add1 d)) (life-name r d))]
          [else (rec-reject "unsupported observation" op)])))
    (define (invoke f args)
      (derive-require (and (eq? f (car defs))
                           (for-all (lambda (v axis) (and (vector? v) (eq? (vector-ref v 0) axis)))
                                    args '(a b))) "changed recursion axes")
      (let ([offset (map (lambda (v) (vector-ref v 1)) args)])
        (derive-require (positive? (apply + offset)) "nondecreasing read")
        (cons 'read offset)))
    (let ([e (derive-unfold defs (car defs) '(#(a 0) #(b 0)) invoke observe)])
      (define (valid? t)
        (or (symbol? t) (exact-real? t) (boolean? t)
            (and (pair? t) (memq (car t) '(read + - * < = min max if)) (for-all valid? (cdr t)))))
      (derive-require (valid? e) "cell returns a cursor")
      e))
  (map (lambda (i) (map (lambda (j) (cell i j)) (iota (+ h 1)))) (iota (+ h 1))))
(define (life-reads e)
  (cond [(not (pair? e)) '()] [(eq? (car e) 'read) (list (cdr e))]
        [else (apply append (map life-reads e))]))
(define (life-grid-code h eqs demand)
  (define rows (length (life-field demand 'live-after)))
  (define vars (map (lambda (i) (life-name 'r (+ 1 i))) (iota rows)))
  (define (partition len alt)
    (let go ([k 0])
      (if (= k h) (alt k) (let ([x (alt k)] [y (go (+ k 1))])
                             (if (equal? x y) x `(if (= ,len ,k) ,x ,y))))))
  (define (read-at dr dc)
    (if (zero? dr) (derive-slot 'rest (sub1 dc))
        (derive-slot (list-ref vars (sub1 dr)) dc)))
  (define env
    (append '((i . i) (j . j))
      (apply append (map (lambda (axis)
                           (map (lambda (d) (cons (life-name axis d)
                                                   (list 'car (life-drop (if (eq? axis 'a) 'xs 'ys) d))))
                                (iota h))) '(a b)))))
  (define cell
    (partition 'i
      (lambda (i)
        (partition 'j (lambda (j) (struct-render (list-ref (list-ref eqs i) j) env read-at))))))
  ;; The first few rows can have absent predecessors. Advance those
  ;; cursors only when present. A read of an absent row is impossible
  ;; by the constructor check, including at non-square boundaries.
  (define walk
    (life-rec 'walk (append '(ys j) vars)
      `(let ((rest (if (null? ys) '()
                       (walk (cdr ys) (- j 1)
                             ,@(map (lambda (v) `(if (null? ,v) ,v (cdr ,v))) vars)))))
         (cons ,cell rest))))
  (define initial (map (lambda (_) ''()) vars))
  (define (length-of xs) `((rec size (zs) (if (null? zs) 0 (+ 1 (size (cdr zs))))) ,xs))
  ;; Return just the live projection. The step at distance d receives
  ;; the dth previous row and no older rows.
  (define result
    (if (zero? rows) '(cons row '())
        (fold-right (lambda (x rest) (list 'cons x rest)) ''()
                    (cons 'row (list-head vars (sub1 rows))))))
  `(lambda (input) (lambda (columns)
     (let ((width ,(length-of 'columns))
           (answer
             ((rec visit (xs)
                (let ((prev (if (null? xs) (cons -1 ,(derive-tuple initial)) (visit (cdr xs))))
                      (i (+ 1 (car prev)))
                      ,@(map (lambda (v k) (list v (derive-slot '(cdr prev) k))) vars (iota rows))
                      (row (,walk columns width ,@vars)))
                  (cons i ,result))) input)))
       (car (car (cdr answer)))))))
;; Branches are exclusive. A single-path computation has no repeated
;; call to share and can be much cheaper without any table.
(define (life-arity e)
  (cond [(not (pair? e)) 0] [(eq? (car e) 'read) 1]
        [(eq? (car e) 'if) (+ (life-arity (cadr e))
                              (max (life-arity (caddr e)) (life-arity (cadddr e))))]
        [else (apply + (map life-arity (cdr e)))]))
(define (life-grid defs)
  (derive-require (equal? (derive-signature defs) '(2)) "expected a two-axis recurrence")
  (let* ([eqs (exists (lambda (h) (derive-try (lambda () (life-equations defs h)))) '(1 2 3))]
         [edges (and eqs (list-sort (lambda (a b) (< (+ (* 10 (car a)) (cadr a)) (+ (* 10 (car b)) (cadr b))))
                                    (fold-left (lambda (acc d) (if (member d acc) acc (cons d acc))) '() (life-reads eqs))))])
    (derive-require (and (pair? edges)
                         (exists (lambda (e) (> (life-arity e) 1)) (apply append eqs))
                         (exists (lambda (d) (positive? (car d))) edges)
                         (exists (lambda (d) (positive? (cadr d))) edges)) "no two-axis dependencies")
    (let* ([h (sub1 (length eqs))] [age (life-offsets (map car edges))])
      (life-plan defs 'live-rows
        (list (list 'depth h) (list 'edges edges) (list 'demand age)
              (list 'columns (life-offsets (map cadr edges))) (list 'cells eqs))
        (life-grid-code h eqs age)))))
