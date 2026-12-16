;; For an additive recurrence the value at a use equals
;; seed + current_prefix - prefix_before_the_first_item. Which ages
;; can observe that difference? Interpret the scalar control until a
;; state repeats. No phase count or parity convention is assumed.
(define (life-constant t)
  (cond [(not (pair? t)) t]
        [(eq? (car t) 'if)
         (let ([test (life-constant (cadr t))])
           (if (boolean? test) (life-constant (if test (caddr t) (cadddr t)))
               (list 'if test (life-constant (caddr t)) (life-constant (cadddr t)))))]
        [else (let ([xs (map life-constant (cdr t))])
                (if (and (memq (car t) '(= < + - * max min)) (for-all exact-real? xs))
                    (perform (car t) xs) (cons (car t) xs)))]))
(define (life-polynomial term seed)
  (define diff (p+ (pconst seed) (p- (pvar 'now) (pvar 'origin))))
  (define (expand t)
    (cond [(eq? t 'value) diff] [(exact-real? t) (pconst t)]
          [else
           (derive-require (and (pair? t) (memq (car t) '(+ - *))) "not a polynomial observation")
           (let ([p ((case (car t) [(+) p+] [(-) p-] [(*) p*]) (expand (cadr t)) (expand (caddr t)))])
             (derive-require (and (<= (length p) 40) (for-all (lambda (u) (<= (length (car u)) 6)) p))
                             "moment budget exceeded")
             p)]))
  (expand term))

(define (life-moment-code proof delta polynomial)
  (define colors (life-field proof 'classes))
  (define classes (filter (lambda (s) (= (list-ref colors s) s)) (iota (length colors))))
  (define (next s) (list-ref colors (list-ref (life-field proof 'advance) s)))
  (define (reads? s) (list-ref (life-field proof 'reads) s))
  (define (power vars x) (length (filter (lambda (v) (eq? v x)) vars)))
  (define (pow x n) (fold-left term* 1 (make-list n x)))
  (define degrees (list-sort < (union (map (lambda (t) (power (car t) 'origin)) polynomial))))
  (define (needed? s) (exists (lambda (q) (and (= s (next q)) (memv q (life-field proof 'live-after)))) classes))
  (define slots (apply append (map (lambda (q) (map (lambda (d) (cons q d)) degrees))
                                  (filter needed? classes))))
  (define (name s d) (string->symbol (format "m~a-~a" s d)))
  (define (moment s d)
    (term+ (if (needed? s) (name s d) 0) (if (zero? s) (pow 'before d) 0)))
  (define (sum f xs) (fold-left term+ 0 (map f xs)))
  (define (read-term term)
    (let ([d (power (car term) 'origin)])
      (term* (term* (cdr term) (pow 'now (power (car term) 'now)))
             (sum (lambda (s) (moment s d)) (filter reads? classes)))))
  (define (update slot)
    (sum (lambda (s) (moment s (cdr slot))) (filter (lambda (s) (= (next s) (car slot))) classes)))
  (define loop
    (life-rec 'step (append '(xs before total) (map (lambda (sd) (name (car sd) (cdr sd))) slots))
      `(if (null? xs) total
           (let ((item (car xs)) (now (+ before ,delta)))
             (step (cdr xs) now (+ total ,(sum read-term polynomial)) ,@(map update slots))))))
  (list slots `(lambda (input) (,loop input 0 0 ,@(make-list (length slots) 0)))))

(define (life-moments defs)
  (define (outer root)
    (derive-unfold defs (cadr defs) (list root)
      (lambda (f args)
        (if (eq? f (car defs))
            (begin (derive-require (equal? (car args) '#(xs)) "shifted invocation")
                   (cons 'call (cdr args)))
            (begin (derive-require (equal? args '(#(tail))) "not a suffix walk") 'rest))) derive-project))
  (define (inner root mode)
    (life-constant
      (derive-unfold defs (car defs) (list root mode 'z)
        (lambda (f args)
          (derive-require (equal? (car args) '#(tail)) "nonunit item step")
          (cons 'call (cdr args))) derive-project)))
  (derive-require (and (equal? (derive-signature defs) '(3 1)) (equal? (outer '#(nil)) 0))
                  "expected an additive summation")
  (let* ([pair (segment-peel (outer '#(xs)) '+ 'call)]
         [seed (caddar pair)] [start (cadar pair)] [delta #f] [poly #f])
    (derive-require (and (eq? (cadr pair) 'rest) (exact-real? seed)) "unknown outer observation")
    (let loop ([mode start] [modes '()] [reads '()])
      (cond
        [(member mode modes) =>
         (lambda (rest)
           (derive-require (and poly (pair? poly)) "no nonzero observations")
           (let* ([n (- (length modes) (length rest))]
                  [proof (life-demand (list-head reads n) (list-tail reads n))]
                  [plan (life-moment-code proof delta poly)])
             (life-plan defs 'live-moments
               (list (list 'demand proof) (list 'modes modes) (list 'increment delta)
                     (list 'observation poly) (list 'slots (car plan))) (cadr plan))))]
        [else
         (derive-require (and (< (length modes) 12) (or (boolean? mode) (exact-real? mode))
                              (equal? (inner '#(nil) mode) 0)) "unbounded control or nonzero base")
         (let* ([pair (segment-peel (inner '#(xs) mode) '+ 'call)]
                [step (caddar pair)] [form (derive-linear step 'z '(item))]
                [reward (rel-replace (cadr pair) step 'value)]
                [p (life-polynomial reward seed)])
           (derive-require (and (equal? (car form) 1) (rel-number? (cadr form) '(item))
                                (or (not delta) (equal? delta (cadr form)))
                                (or (null? p) (not poly) (equal? poly p))) "nonuniform update or observation")
           (set! delta (cadr form))
           (unless (null? p) (set! poly p))
           (loop (cadar pair) (append modes (list mode)) (append reads (list (pair? p)))))]))))
