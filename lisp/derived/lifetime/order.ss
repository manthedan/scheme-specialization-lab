;; Ask which earlier observation can be erased in every context.
;; The three ranks exhaust weak orders. The reducer must select one
;; of its arguments, commute, associate and absorb repeated copies.
(define (life-erase f)
  (define (join x y) (rel-run f x y))
  (derive-require (and (eq? (rel-type f) 'key)
    (for-all (lambda (v)
      (apply (lambda (x y z)
        (and (memv (join x y) (list x y)) (= (join x y) (join y x))
             (= (join x (join y z)) (join (join x y) z)))) v)) rel-triples))
    "no order reduction")
  ;; Search independent predicates on the two sides of an occurrence.
  ;; For each pair, exactly one owner must remain, even under ties.
  ;; An erased operand must be invisible to every subsequent reduction.
  (let ()
    (define masks
      (fold-right (lambda (r sets) (append sets (map (lambda (s) (cons r s)) sets))) '(()) rel-cases))
    (define (try left right)
      (define (wins? x y) (and (memq (rel-of x y) left) #t))
      (define (loses? x y) (and (memq (rel-of x y) right) #t))
      (and
        (for-all
          (lambda (v)
            (apply
              (lambda (x y z)
                (let ([keep (if (wins? x y) x y)])
                  (and (not (eq? (wins? x y) (loses? x y)))
                       (= (join x y) keep) (= (join (join x y) z) (join keep z))
                       ;; Ordered pairs must compose transitively. In
                       ;; particular, i cannot die before its child j.
                       (or (not (and (wins? x y) (wins? y z))) (wins? x z))
                       (or (not (and (loses? x y) (loses? y z))) (loses? x z)))))
              v))
          rel-triples)
        (list left right)))
    (define solutions
      (filter values (apply append (map (lambda (a) (map (lambda (b) (try a b)) masks)) masks))))
    (derive-require (pair? solutions) "unproved lifetime boundaries")
    (list (list 'boundaries (list-sort (lambda (x y) (< (length (car x)) (length (car y)))) solutions))
          '(replacement-lifetimes nested))))

;; Reduce a whole set of uses at its last possible observation. A
;; position i owns exactly starts in (left,i] and ends in [i,right).
;; Age is affine, so its sum is determined by its mean and count. Its
;; extremum is attained at one of the two ends of the age interval.
(define (life-settle op slope intercept)
  (define (at age) (term+ (term* slope age) intercept))
  (define span '(- (- t left) 2))
  (if (eq? op '+)
      (term* '(* (- i left) (- t i)) (at (term* 1/2 span)))
      (if (equal? slope 0) intercept (list op (at 0) (at span)))))

(define life-half
  '((rec measure (ys)
      (if (null? ys) 0 (if (null? (cdr ys)) 0 (+ 1 (measure (cdr (cdr ys))))))) input))

;; No set of starts. Use ordinary calls to nest noncrossing lifetimes.
;; A child stops at its first replacing value, returning that unconsumed
;; suffix and its position. Each input item opens and closes one call.
;; A list result is composed in input order using guest functions.
(define (life-order-code demand boundary key reward)
  (define width (life-width demand))
  (define better
    (case (caar boundary)
      [(<) (if (memq '= (car boundary)) '(if (< incoming parent) #f #t) '(< parent incoming))]
      [else (if (memq '= (car boundary)) '(if (< parent incoming) #f #t) '(< incoming parent))]))
  (define unit (if width '(lambda (tail) tail) 0))
  (define (combine)
    (if width
        ;; Intersect the ownership rectangle with end=start+k-1.
        '(let ((n (- (min i (- t k)) (max left (- i k)))))
           (lambda (tail)
             (prior ((rec emit (n) (lambda (ys) (if (< n 1) ys (emit (- n 1) (cons h ys)))))
                     n (inside tail)))))
        (let ([op (car reward)])
          (list op 'prior (list op 'inside (apply life-settle reward))))))
  (define finish '(cons xs (cons t prior)))
  (define body
    (life-rec 'visit '(xs t left parent prior)
      `(if (null? xs) ,finish
           (let ((item (car xs)) (incoming ,key))
             (if (if (< left 0) #t ,better)
                 (let ((i t) (h incoming)
                       (child (visit (cdr xs) (+ 1 i) i h ,unit))
                       (t (car (cdr child))) (inside (cdr (cdr child))))
                   (visit (car child) t left parent ,(combine)))
                 ,finish)))))
  ;; In a sibling sequence, the left blocker of the new winner is the
  ;; parent, even when earlier siblings have already returned.
  (define run `(cdr (cdr (,body input 0 -1 0 ,unit))))
  (cond [(not width) `(lambda (input) ,run)]
        [(eq? width 'parameter)
         `(lambda (input) (lambda (k) (if (< k 1) '() (,run '()))))]
        [else `(lambda (input) (let ((k ,(if (number? width) width (term+ 1 life-half)))) (,run '())))]))

(define (life-ordered defs width selector key reward)
  (let* ([demand (life-span width)] [facts (life-erase selector)])
    (life-plan defs 'live-intervals
      (append (list (list 'demand demand) (list 'selector selector) (list 'key key)
                    (list 'reward reward)) facts)
      (life-order-code demand (car (life-field facts 'boundaries)) key reward))))
(define (life-slices defs)
  (segment-equation defs
    (lambda (op seed distance next term)
      (let* ([factor (rel-factor next)] [selector (car factor)] [item (cadr factor)]
             [money (rel-replace term next 'h)])
        (derive-require (and (or (exact-real? seed) (equal? item seed))
                             (rel-number? money (if distance '(h distance) '(h)))) "nonlocal reward")
        (let* ([ab (derive-linear money 'distance '(h))]
               [b (term+ (cadr ab) (term* (car ab) (or distance 0)))])
          (life-ordered defs #f selector (derive-subst next (list (cons 'z seed)))
                        (list op (car ab) b)))))))

(load "lisp/derived/lifetime/difference.ss")
(define (life-ranges defs)
  (let ([s (or (derive-try (lambda () (win-fixed defs)))
               (derive-try (lambda () (counted-equation defs))) (win-range defs))])
    (cond [(eq? (car s) 'rolling) (life-roll defs 'half (cadr s))]
          [(eq? (caddr s) '+) (life-roll defs (cadr s) 'cons)]
          [else (life-ordered defs (cadr s) (caddr s) 'item #f)])))
