;; A predicate (or multiplicity function) on a parameter can be
;; represented by its finite support. Invert the affine argument of
;; every recursive call to get translations of the previous support.
(define (discover-translations source)
  (define defs (struct-definitions source 1))
  (define entry (and (= (length defs) 2) (suffix-entry defs)))
  (define (derive boolean?)
    (define eqs (suffix-equations defs boolean?))
    (define base (car eqs))
    (define extreme (and (not boolean?) (pair? (cadr eqs))
                         (memq (caadr eqs) '(min max)) (caadr eqs)))
    (define test (if boolean? base
                     (and (pair? base) (eq? (car base) 'if) (equal? (cddr base) '(1 0)) (cadr base))))
    (define seed (and (pair? test) (eq? (car test) '=)
                      (cond [(eq? (cadr test) 'wanted) (caddr test)]
                            [(eq? (caddr test) 'wanted) (cadr test)] [else #f])))
    (define (shift x)
      (define (plain? t) (and (not (index-occurs? 'wanted t)) (not (index-occurs? 'read t))
                              (not (index-occurs? 'probe t))))
      (cond [(eq? x 'wanted) 0]
            [(and (pair? x) (memq (car x) '(+ -)) (eq? (cadr x) 'wanted) (plain? (caddr x)))
             (if (eq? (car x) '-) (caddr x) (list '- 0 (caddr x)))]
            [(and (pair? x) (eq? (car x) '+) (eq? (caddr x) 'wanted) (plain? (cadr x)))
             (list '- 0 (cadr x))]
            [else (rec-reject "expected a translation of the parameter" x)]))
    (define (choices e)
      (cond [(and (pair? e) (eq? (car e) (if boolean? 'probe 'read))) (list (shift (cadr e)))]
            [(and boolean? (pair? e) (eq? (car e) 'if) (eq? #t (caddr e)))
             (append (choices (cadr e)) (choices (cadddr e)))]
            [(and (not boolean?) (pair? e) (eq? (car e) (or extreme '+)))
             (append (choices (cadr e)) (choices (caddr e)))]
            [else (rec-reject "expected alternatives on the same tail" e)]))
    (unless (or extreme (exact-real? seed)) (rec-reject "expected singleton support" base))
    (let ([ds (choices (cadr eqs))])
      (unless (<= 2 (length ds) 16) (rec-reject "expected 2 to 16 alternatives" ds))
      (if extreme
          (vector 'translations defs extreme (cadr entry) ds base)
          (vector 'translations defs (if boolean? 'union 'sum) (- (cadr entry) seed) ds))))
  (unless entry (rec-reject "expected a constant initial query" source))
  (guard (ex [(and (who-condition? ex) (eq? 'incrementalize (condition-who ex))) (derive #f)])
    (derive #t)))

(define (natural-shifts? shifts)
  `((rec check (xs)
      (if (null? xs) #t
          (let ((value (car xs)))
            ,(fold-right
               (lambda (d next)
                 (if (equal? d 0) next
                     `(let ((delta ,d))
                        (if (whole? delta) (if (< delta 0) #f ,next) #f))))
               '(check (cdr xs)) shifts)))) input))

(define (translations-program p)
  (define op (vector-ref p 2))
  (define boolean? (eq? 'union op))
  (define extreme? (memq op '(min max)))
  (define target (vector-ref p 3))
  (define shifts (vector-ref p 4))
  (define bitmap? (and boolean? (integer? target) (<= 0 target 65535)))
  ;; Only a lookup at a single target permits pruning. Extremizing
  ;; an arbitrary terminal score requires the whole reachable set.
  (define bounded?
    (and (not extreme?) (integer? target) (<= 0 target) (natural-shifts? shifts)))
  (define (answer)
    (case op
      [(union) `(hash-has? (cdr result) ,target)]
      [(sum) `(hash-get (cdr result) ,target 0)]
      [else
       `((rec reduce (keys)
           (let ((wanted (- ,target (car keys))) (score ,(vector-ref p 5)))
             (if (null? (cdr keys)) score (,op score (reduce (cdr keys))))))
         (car result))]))
  (define (bitmap)
    (define (move d) (if (equal? d 0) 'prev `(bits-move prev ,d ,target)))
    (define next (fold-left (lambda (acc d) `(bits-or ,acc ,(move d))) (move (car shifts)) (cdr shifts)))
    `(bit-member?
       ((rec walk (xs)
          (if (null? xs) 1
              (let ((value (car xs)) (prev (walk (cdr xs)))) ,next))) input) ,target))
  ;; Each key occurs once in the frontier. Consult only the previous
  ;; map for its multiplicity. Repeated choices count separately.
  (define (sparse)
    (define next (fold-left (lambda (acc d) `(extend ,d ,acc)) '(cons '() (empty-hash)) shifts))
    `(let ((result
             ((rec walk (xs)
                (if (null? xs) (cons '(0) (hash-put (empty-hash) 0 1))
                    (let ((value (car xs)) (prev (walk (cdr xs)))
                          (extend
                            (lambda (delta) (lambda (out)
                              ((rec loop (keys)
                                 (lambda (acc)
                                   (if (null? keys) acc
                                       (let ((k (car keys)) (j (+ k delta)) (tbl (cdr acc)))
                                         (loop (cdr keys)
                                           (if (if bounded (< ,target j) #f) acc
                                               (let ((seen (hash-has? tbl j)))
                                                 (cons (if seen (car acc) (cons j (car acc)))
                                                       (hash-put tbl j
                                                         ,(if (or boolean? extreme?) 1
                                                              '(+ (hash-get tbl j 0)
                                                                  (hash-get (cdr prev) k 0))))))))))))
                               (car prev) out)))))
                      ,next))) input)))
       ,(answer)))
  `(lambda (input)
     (let ((bounded ,bounded?))
       ,(if bitmap? `(if bounded ,(bitmap) ,(sparse)) (sparse)))))

;; Infer a closed interval of scalar arguments. A test k < d
;; establishes k >= d on its false edge. Once each d is known to be
;; a natural number, every guarded k-d stays in [0, initial k].
(define (discover-budget source)
  (define defs (struct-definitions source 1))
  (define entry (and (= (length defs) 2) (suffix-entry defs)))
  (define eqs (suffix-equations defs #f))
  (define costs '())
  (define (prove t bounds)
    (when (pair? t)
      (case (car t)
        [(read)
         (let ([k (cadr t)])
           (unless (eq? k 'wanted)
             (unless (and (pair? k) (eq? (car k) '-) (eq? (cadr k) 'wanted)
                          (member (caddr k) bounds))
               (rec-reject "budget may escape the interval" t))
             (unless (member (caddr k) costs) (set! costs (cons (caddr k) costs)))))]
        [(if)
         (let* ([test (cadr t)]
                [less? (and (pair? test) (eq? (car test) '<))]
                [amount (and less? (cond [(eq? (cadr test) 'wanted) (caddr test)]
                                        [(eq? (caddr test) 'wanted) (cadr test)] [else #f]))]
                [known (and amount (not (index-occurs? 'wanted amount)) (not (index-occurs? 'read amount)))])
           (prove test bounds)
           (prove (caddr t) (if (and known (eq? (caddr test) 'wanted)) (cons amount bounds) bounds))
           (prove (cadddr t) (if (and known (eq? (cadr test) 'wanted)) (cons amount bounds) bounds)))]
        [else (for-each (lambda (x) (prove x bounds)) (cdr t))])))
  (unless (and entry (integer? (cadr entry)) (<= 0 (cadr entry) 4095) (exact-real? (car eqs)))
    (rec-reject "expected a small initial budget and constant seed" source))
  (prove (cadr eqs) '())
  (when (null? costs) (rec-reject "no guarded decrements" source))
  (vector 'budget defs (cadr entry) costs (car eqs) (cadr eqs)))

(define (budget-program p)
  (define limit (vector-ref p 2))
  (define step
    (struct-render (vector-ref p 5) '((wanted . wanted) (value . value))
                   (lambda (k) (list 'array-ref 'previous k))))
  ;; An input that violates the numeric precondition runs the original
  ;; definition. For valid costs only two immutable rows need to be live.
  `(lambda (input)
     (if ,(natural-shifts? (vector-ref p 3))
         (array-ref
           ((rec walk (xs)
              (if (null? xs) (make-array ,(+ limit 1) ,(vector-ref p 4))
                  (let ((value (car xs)) (previous (walk (cdr xs))))
                    ((rec build (wanted)
                       (lambda (row)
                         (if (< ,limit wanted) row
                             (build (+ wanted 1) (array-push row ,step)))))
                     0 (make-array 0 0)))))
            input) ,limit)
         (,(structural-original p) input))))
