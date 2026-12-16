;; Array facts are #(array length default overrides). Map and set facts
;; are #(kind complete? unused entries). An explicit absent entry differs
;; from a present value whose contents are unknown.
(define (collection-field v key)
  (cond [(assoc key (vector-ref v 3)) => cdr]
        [(eq? (vector-ref v 0) 'array) (vector-ref v 2)]
        [(vector-ref v 1) 'absent]
        [else 'maybe]))
(define (collection-put fields key x)
  (cons (cons key x) (remp (lambda (b) (equal? (car b) key)) fields)))
(define (array-fact n fill entries)
  (if (<= (length entries) 32) (vector 'array n fill entries)
      (vector 'array n (fold-left ai-join fill (map cdr entries)) '())))
(define (map-fact kind complete? entries)
  (let ([xs (if complete? (remp (lambda (b) (eq? 'absent (cdr b))) entries) entries)])
    (if (> (length xs) 32) (vector kind #f #f (list-head xs 32))
        (vector kind complete? #f xs))))
(define (collection-join a b)
  (define kind (vector-ref a 0))
  (define keys (fold-left (lambda (xs x) (if (member x xs) xs (cons x xs)))
                          '() (map car (append (vector-ref a 3) (vector-ref b 3)))))
  (define (merge k)
    (let ([x (collection-field a k)] [y (collection-field b k)])
      (cons k (cond [(and (eq? x 'absent) (eq? y 'absent)) 'absent]
                    [(or (symbol? x) (symbol? y)) 'maybe]
                    [else (ai-join x y)]))))
  (and (eq? kind (vector-ref b 0))
       (if (eq? kind 'array)
           (and (= (vector-ref a 1) (vector-ref b 1))
                (array-fact (vector-ref a 1) (ai-join (vector-ref a 2) (vector-ref b 2))
                            (map merge keys)))
           (let ([xs (map merge keys)])
             (map-fact kind (and (vector-ref a 1) (vector-ref b 1)
                                 (not (exists (lambda (kv) (eq? 'maybe (cdr kv))) xs)))
                       (remp (lambda (b) (eq? 'maybe (cdr b))) xs))))))
(define (collection-transfer op args data env)
  (define a (and (pair? args) (car args)))
  (define b (and (pair? args) (pair? (cdr args)) (cadr args)))
  (define obj (component a 'collections))
  (define kind (and obj (vector-ref obj 0)))
  (define (exact-size v)
    (and (ai-known? v) (fixnum? (ai-constant v)) (>= (ai-constant v) 0) (ai-constant v)))
  (define (project x) (and (pair? x) (make-projection x)))
  (define (range v)
    (or (component v 'interval) (let ([i (exact-size v)]) (and i (cons i i)))))
  (case op
    [(array-input) (array-fact data '() '())]
    [(literal)
     (cond [(guest-kind? data 'array)
            (let ([n (vector-ref data 1)])
              (array-fact n '()
                (if (<= n 32)
                    (map (lambda (i) (cons i (ai-literal (guest-array-op 'array-ref data i #f)))) (iota n))
                    '())))]
           [(or (guest-kind? data 'hash) (guest-kind? data 'set))
            (map-fact (vector-ref data 0) (zero? (vector-ref data 1)) '())]
           [else #f])]
    [(array? hash? set?)
     (and obj (make-proof (eq? kind (case op [(array?) 'array] [(set?) 'set] [else 'hash]))))]
    [(make-array) (and (exact-size a) (array-fact (exact-size a) b '()))]
    [(array-length) (and (eq? kind 'array) (make-proof (vector-ref obj 1)))]
    [(array-push)
     (and (eq? kind 'array)
          (let ([n (vector-ref obj 1)])
            (and (fixnum? (+ n 1))
                 (array-fact (+ n 1) (vector-ref obj 2) (collection-put (vector-ref obj 3) n b)))))]
    [(array-ref array-set)
     (and (eq? kind 'array)
          (let ([r (range b)] [n (vector-ref obj 1)] [fill (vector-ref obj 2)] [xs (vector-ref obj 3)])
            (and r (<= 0 (car r) (cdr r)) (< (cdr r) n)
                 (let* ([lo (car r)] [hi (cdr r)]
                        [inside? (lambda (kv) (<= lo (car kv) hi))]
                        [hits (filter inside? xs)])
                   (cond
                     [(eq? op 'array-ref)
                      (project (fold-left ai-join
                                 (if (= (length hits) (+ 1 (- hi lo))) 'bottom fill) (map cdr hits)))]
                     [(= lo hi) (array-fact n fill (collection-put xs lo (caddr args)))]
                     [(<= (- hi lo) 31)
                      (array-fact n fill
                        (fold-left (lambda (out j)
                                     (let ([i (+ lo j)])
                                       (collection-put out i (ai-join (collection-field obj i) (caddr args)))))
                                   xs (iota (+ 1 (- hi lo)))))]
                     [else
                      (array-fact n (ai-join fill (caddr args))
                        (map (lambda (kv) (if (inside? kv) (cons (car kv) (ai-join (cdr kv) (caddr args))) kv)) xs))])))))]
    [(empty-hash empty-set) (map-fact (if (eq? op 'empty-set) 'set 'hash) #t '())]
    [(hash-get hash-has? hash-size hash-put hash-remove set-has? set-size set-add set-remove)
     (and (eq? kind (if (memq op '(set-has? set-size set-add set-remove)) 'set 'hash))
          (let ([complete? (vector-ref obj 1)] [entries (vector-ref obj 3)])
            (cond
              [(memq op '(hash-size set-size)) (and complete? (make-proof (length entries)))]
              [(and (ai-known? b) (guest-key? (ai-constant b)))
               (let* ([k (ai-constant b)] [v (collection-field obj k)])
                 (case op
                   [(hash-get) (and (not (eq? v 'maybe)) (project (if (eq? v 'absent) (caddr args) v)))]
                   [(hash-has? set-has?) (and (not (eq? v 'maybe)) (make-proof (not (eq? v 'absent))))]
                   [else (map-fact kind complete?
                           (collection-put entries k
                             (case op [(hash-put) (caddr args)] [(set-add) '()] [else 'absent])))]))]
              [(memq op '(hash-put hash-remove set-add set-remove))
               (let ([r (range b)])
                 (map-fact kind #f
                   (if r (filter (lambda (kv)
                                   (not (and (int-literal? (car kv)) (<= (car r) (car kv) (cdr r)))))
                                 entries) '())))]
              [else #f])))]
    [else #f]))
(define collections-domain (simple-domain 'collections collection-transfer collection-join))
