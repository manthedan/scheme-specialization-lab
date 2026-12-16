;; Split both alphabets at every literal and keep a representative of
;; each nonempty Unicode cell. No surrogate is a Scheme character.
(define (shared-alphabet left right)
  (unless (and left right (verified-finite-updates? left) (verified-finite-updates? right))
    (rec-reject "expected two verified finite summaries" 'intersection))
  (let ([cuts (sort < (union (finite-cuts left) (finite-cuts right)))])
    (unless (for-all (lambda (x) (and (fixnum? x) (<= 0 x #x10ffff))) cuts)
      (rec-reject "expected character cuts" cuts))
    (filter (lambda (x) (and (<= 0 x #x10ffff) (not (<= #xd800 x #xdfff))))
            (append (list 0 #xe000) cuts (map add1 cuts)))))
(define (input-column p x)
  (let cell ([xs (finite-cuts p)])
    (cond [(or (null? xs) (< x (car xs))) 0] [(= x (car xs)) 1]
          [else (+ 2 (cell (cdr xs)))])))
(define (input-move p q col) (list-ref (vector-ref (finite-moves p) q) col))

;; Intersect two independently compiled right folds. Both consume the
;; same character. Every string is the reverse of some path. Reaching
;; two accepting classes at once is equivalent to a common string.
(define-record-type intersection (fields machine block seed alphabet left right))
(define (intersect-plans left right)
  (let* ([chars (shared-alphabet left right)]
         [a (finite-state-count left)] [b (finite-state-count right)]
         [id (lambda (i j) (+ (* i b) j))] [ids (iota (* a b))]
         [goal (fold-left (lambda (mask k)
                            (if (and (vector-ref (finite-answers left) (quotient k b))
                                     (vector-ref (finite-answers right) (modulo k b)))
                                (bitwise-copy-bit mask k 1) mask)) 0 ids)]
         [ops '()] [alphabet '()])
    (define (add! x)
      (let* ([u (input-column left x)] [v (input-column right x)]
             [rows (map (lambda (k)
                          (cons k (singleton (id (input-move left (quotient k b) u)
                                                 (input-move right (modulo k b) v))))) ids)])
        (unless (exists (lambda (op) (equal? rows (cdr op))) ops)
          (let ([name (string->symbol (format "class~a" (length ops)))])
            (set! alphabet (cons (cons name (integer->char x)) alphabet))
            (set! ops (cons (cons name rows) ops))))))
    (for-each add! chars)
    (let* ([arms (map (lambda (op) (list (car op))) ops)]
           [choice (fold-left (lambda (x y) (list (list 'either x y))) (car arms) (cdr arms))])
      (make-intersection (cons goal ops) (list (list 'repeat choice))
                         (singleton (id (car (summary-empty left)) (car (summary-empty right))))
                         alphabet left right))))
(define (common-language p q)
  (intersect-plans (regex-plan-finite (compile-regex p)) (regex-plan-finite (compile-regex q))))
(define (multiple-of n) (string-append "(" (make-string n #\a) ")*"))
(define (period-problem offset)
  (common-language (multiple-of 14) (string-append (make-string offset #\a) (multiple-of 16))))

;; A disjointness certificate is simply an inductive invariant. The
;; checker operates directly on the unoptimized product transitions.
(define (disjoint-certificate? example mask)
  (guard (e [else #f])
    (let ([m (intersection-machine example)] [start (intersection-seed example)])
      (and (in-mask? mask (atoms m))
           (= start (bitwise-and start mask)) (not (possible? (car m) mask))
           (for-all (lambda (op)
                      (for-all (lambda (row)
                                 (or (not (bitwise-bit-set? mask (car row)))
                                     (= (cdr row) (bitwise-and mask (cdr row))))) (cdr op)))
                    (cdr m))))))

;; Extract a shortest witness *after* the solver reports intersection.
;; Prepend the representative of each traversed cell because the source
;; automata consume right to left. The caller checks both interpreters.
(define (common-witness example answer)
  (let* ([m (intersection-machine example)] [n (atoms m)]
         [start (bitwise-first-bit-set (intersection-seed example))]
         [seen (make-vector n #f)]
         [edges (map (lambda (op) (list->vector (map cdr (cdr op)))) (cdr m))])
    (vector-set! seen start #t)
    (and (possible? (car m) answer)
         (let loop ([front (list (list start))] [later '()])
           (cond [(null? front) (and (pair? later) (loop (reverse later) '()))]
                 [(bitwise-bit-set? (car m) (caar front)) (list->string (cdar front))]
                 [else
                  (let ([from (caar front)] [word (cdar front)])
                    (loop (cdr front)
                      (fold-left (lambda (rest op col)
                                   (let ([to (bitwise-first-bit-set (vector-ref col from))])
                                     (if (or (vector-ref seen to) (not (bitwise-bit-set? answer to)))
                                         rest
                                         (begin (vector-set! seen to #t)
                                                (cons (cons to (cons (cdr op) word)) rest)))))
                                 later (intersection-alphabet example) edges)))])))))
