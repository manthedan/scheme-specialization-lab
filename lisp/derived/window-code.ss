;; Lower an interval of live map entries to the guest's normal immutable
;; array. A bounded live interval can reuse physical memory modulo its
;; capacity. Addresses at an insertion or a read differ from their
;; physical representative by at most one capacity between rebases.
(define (win-add x n)
  (cond [(zero? n) x] [(number? x) (+ x n)] [(positive? n) (list '+ x n)]
        [else (list '- x (- n))]))
(define (win-loop name args body)
  `(rec ,name (,(car args))
     ,(fold-right (lambda (v e) `(lambda (,v) ,e)) body (cdr args))))
(define (win-length xs)
  `((rec size (ys) (if (null? ys) 0 (+ 1 (size (cdr ys))))) ,xs))
(define win-half
  '((rec measure-pairs (ys)
      (if (null? ys) 0 (if (null? (cdr ys)) 0 (+ 1 (measure-pairs (cdr (cdr ys))))))) input))

(define (window-memory-code spec facts layout)
  (define range? (eq? (car spec) 'range))
  (define (action phase) (win-field layout phase))
  (define (dl op) (list-ref op 3))
  (define (du op) (list-ref op 4))
  (define store (action 'store))
  (define (index op)
    (let ([i (win-add (cadr op) (caddr op))])
      (if range?
          `(let ((i ,i)) (if (< i 0) (+ i capacity) (if (< i capacity) i (- i capacity))))
          i)))
  (define (guard pred z arg)
    (derive-subst pred (list (cons 'z z) (cons 'arg arg))))
  (define (branch test yes no)
    (if (and (derive-form? test 'if 3) (equal? (cddr test) '(#f #t)))
        (list 'if (cadr test) no yes)
        (list 'if test yes no)))
  ;; A filter only changes the bound whose delta was proved nonzero.
  ;; Carry a reduction along when the source observes removed records.
  (define (filter-bindings phase test observed?)
    (let* ([op (action phase)] [v (if (zero? (dl op)) 'u 'l)]
           [step (win-add v (+ (dl op) (du op)))]
           [done (if observed? `(cons ,v best) v)]
           [cost (and observed? (win-add '(- t (cdr cell)) (list-ref spec 4)))]
           [go (if observed? `(visit ,step (min best ,cost)) `(visit ,step))]
           [body `(if (= l u) ,done
                      (let ((cell (array-ref mem ,(index op)))) ,(branch test go done)))]
           [args (if observed? (list v 'best) (list v))]
           [visit (win-loop 'visit args body)]
           ;; Forward a value from the preceding store when the solver
           ;; chose inverse edits. The intervening filter acts at the
           ;; opposite address, so this record survives unless all went.
           [forward? (and (not range?) (eq? phase 'reduce)
                          (not (eq? (car (action 'retire)) (car op)))
                          (= 0 (+ (dl store) (dl op))) (= 0 (+ (du store) (du op))))]
           [run (if forward?
                    (branch (guard (win-field facts 'remove-test) 'prefix 'key)
                            `(if (= l u) ,v (,visit ,step)) v)
                    (cons visit args))])
      (if observed? `((pair ,run) (,v (car pair)) (best (cdr pair)))
          (list (list v run)))))
  (define filters
    (append
      (filter-bindings 'retire
        (guard (win-field facts 'retire-test) (if range? '(cdr cell) '(car cell)) 'cut)
        (not range?))
      (filter-bindings 'reduce
        (guard (win-field facts 'remove-test) '(car cell) 'key) #f)))
  (define insert
    (filter (lambda (b) (not (eq? (car b) (cadr b))))
            `((mem (array-set mem ,(index store) (cons key t)))
              (l ,(win-add 'l (dl store))) (u ,(win-add 'u (du store))))))
  (define (range-code)
    (define width (cadr spec))
    (define next
      '(let ((shift (if (< l 0) capacity (if (< l capacity) 0 (- 0 capacity)))))
         (scan (cdr xs) (+ t 1) (+ l shift) (+ u shift) mem)))
    (define loop
      (win-loop 'scan '(xs t l u mem)
        `(if (null? xs) '()
             (let ((key (car xs)) (cut (- (+ 1 t) capacity)) ,@filters ,@insert)
               (if (< cut 0) ,next
                   (cons (car (array-ref mem ,(index (action 'read)))) ,next))))))
    ;; For an external width avoid allocating more slots than the input.
    (define run `(,loop input 0 0 0 (make-array capacity #f)))
    (if (eq? width 'parameter)
        `(lambda (input) (lambda (capacity)
           (if (< capacity 1) '() (if (< ,(win-length 'input) capacity) '() ,run))))
        `(lambda (input)
           (let ((capacity ,(if (number? width) width `(+ 1 ,win-half)))) ,run))))
  (define (hit-code)
    (define loop
      (win-loop 'scan '(xs t l u mem prefix best)
        `(if (null? xs) best
             (let ((item (car xs)) (key ,(term+ 'prefix (cadr spec)))
                   (cut ,(win-add 'key (caddr spec))) ,@filters ,@insert)
               (scan (cdr xs) (+ 1 t) l u mem key best)))))
    ;; An unbounded scan makes at most n+1 writes, including P[0].
    (define base (if (negative? (dl store)) 'capacity 0))
    `(lambda (input)
       (let ((capacity (+ 1 ,(win-length 'input)))
             (l ,base) (u ,base) (t 0) (key 0)
             (mem (make-array capacity #f)) ,@insert
             (answer (,loop input 1 l u mem 0 ,(list-ref spec 5))))
         ,(list-ref spec 6))))
  (if range? (range-code) (hit-code)))

;; For small static stencils, retain the overlapping projections in
;; scalar registers. There is no per-item aggregate storage to allocate.
(define (win-registers width selector)
  (define vars (map slot-name (iota (sub1 width))))
  (define (combine a b) (derive-subst selector (list (cons 'z a) (cons 'arg b))))
  (define body
    (win-loop 'emit (cons 'xs vars)
      `(if (null? xs) xs
           (let ((v (car xs)))
             (cons ,(fold-right combine 'v vars)
                   (emit (cdr xs) ,@(cdr vars) v))))))
  `(lambda (xs)
     ,(fold-right (lambda (v e) `(if (null? xs) xs (let ((,v (car xs)) (xs (cdr xs))) ,e)))
                  `(,body xs ,@vars) vars)))

;; Addition has an inverse. The outgoing and incoming cursors differ
;; by exactly the inferred width, including width zero.
(define (win-rolling op)
  `(lambda (input)
     ((rec seed (xs) (lambda (left) (lambda (acc)
        (if (= left 0)
            ((rec slide (out) (lambda (in) (lambda (sum)
               (if (null? in) sum
                   (,op sum (slide (cdr out) (cdr in) (+ (- sum (car out)) (car in))))))))
             input xs acc)
            (seed (cdr xs) (- left 1) (+ acc (car xs)))))))
      input ,win-half 0)))
