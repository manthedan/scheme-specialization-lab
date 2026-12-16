;; Each argument denotes a suffix of its own original list. A symbolic
;; call carries the number of tails taken on each axis, independent of
;; the path used to reach that pair. The order is (empty/empty,
;; empty/pair, pair/empty, pair/pair).
;; Boolean cells use a distinct marker during type checking. Unify both
;; representations only after all four constructors agree on the type.
(define (grid-cases defs)
  (guard (ex [(discovery-miss? ex) (grid-cases-of defs #t)])
    (grid-cases-of defs #f)))
(define (grid-cases-of defs boolean?)
  (unless (= 1 (length defs)) (rec-reject "expected a single binary definition" defs))
  (let ([d (car defs)])
    (define (one a? b?)
      (define (project op v)
        (unless (vector? v) (rec-reject "expected a suffix" v))
        (let* ([axis (vector-ref v 0)] [offset (vector-ref v 1)]
               [live? (if (eq? axis 'x) a? b?)] [size (if (eq? axis 'x) 'i 'j)])
          (cond [(eq? op 'length)
                 (cond [(not live?) 0] [(zero? offset) size] [else (list '- size offset)])]
                [(positive? offset) (rec-reject "only immediate successors are supported" op)]
                [(eq? op 'null?) (not live?)]
                [(eq? op 'pair?) live?]
                [(not live?) (rec-reject "projection of empty suffix" op)]
                [(eq? op 'car) axis]
                [(eq? op 'cdr) (vector axis (+ offset 1))]
                [else (rec-reject "unsupported list observation" op)])))
      (define (invoke f args)
        (unless (and (for-all vector? args)
                     (eq? (vector-ref (car args) 0) 'x) (eq? (vector-ref (cadr args) 0) 'y))
          (rec-reject "call must preserve both list origins" args))
        (let ([dx (vector-ref (car args) 1)] [dy (vector-ref (cadr args) 1)])
          (when (zero? (+ dx dy)) (rec-reject "call does not decrease" args))
          (list (if boolean? 'probe 'read) dx dy)))
      (define (normalize e)
        (cond [(not (pair? e)) e] [(eq? (car e) 'probe) (cons 'read (cdr e))]
              [else (cons (car e) (map normalize (cdr e)))]))
      (normalize (apply struct-unfold defs d (list '#(x 0) '#(y 0)) project invoke
                        (if boolean? '(#t) '()))))
    (list (one #f #f) (one #f #t) (one #t #f) (one #t #t))))
(define (discover-grid source)
  (let* ([defs (struct-definitions source 2)] [cases (grid-cases defs)]
         [deps (struct-reads cases)])
    (when (null? deps) (rec-reject "no suffix dependencies" source))
    (vector 'grid defs cases deps)))
(define (grid-dependencies p) (vector-ref p 3))
(define (grid-cell p) (list-ref (vector-ref p 2) 3))
(define (grid-render p flip? row? col? vars fetch)
  (let* ([a (if flip? col? row?)] [b (if flip? row? col?)]
         [e (list-ref (vector-ref p 2) (+ (if a 2 0) (if b 1 0)))])
    (struct-render e
      (map cons '(x y i j) (if flip? (list (cadr vars) (car vars) (cadddr vars) (caddr vars)) vars))
      (lambda (dx dy) (if flip? (fetch dy dx) (fetch dx dy))))))

;; A complete row is (row-length . values), in suffix order from the
;; entire column list to (). A recursive column walk returns a matching
;; list of answers and the remaining column length. Each lookup is local.
(define (grid-row-source p flip? row?)
  (define (expression col?)
    (grid-render p flip? row? col? '(item (car ys) i j)
      (lambda (dr dc)
        (cond [(zero? dr) '(car (cdr next))]
              [(zero? dc) '(car above)]
              [else '(car (cdr above))]))))
  (let ([build
         `(let ((i ,(if row? '(+ 1 (car prev)) 0))
                (row
                  ((rec walk (z)
                     (let ((ys (car z)) (above (cdr z)))
                       (if (null? ys)
                           (let ((j 0)) (cons j (cons ,(expression #f) '())))
                           (let ((next (walk (cons (cdr ys) ,(if row? '(cdr above) ''()))))
                                 (j (+ 1 (car next))))
                             (cons j (cons ,(expression #t) (cdr next)))))))
                   (cons columns ,(if row? '(cdr prev) ''())))))
            (cons i (cdr row)))])
    `(lambda (columns) ,(if row? `(lambda (item) (lambda (prev) ,build)) build))))
(define (grid-seed-source p) (grid-row-source p #f #f))
(define (grid-push-source p) (grid-row-source p #f #t))
(define (grid-seed p ys) (guest-result (guest-call (grid-seed-source p) ys)))
(define (grid-push p ys x prev) (guest-result (guest-call (grid-push-source p) ys x prev)))
(define (grid-answer row) (cadr row))
(define (grid-rectangular-program p)
  (define (oriented flip?)
    `(let ((columns ,(if flip? 'a 'b))
           (seed (,(grid-row-source p flip? #f) columns))
           (push (,(grid-row-source p flip? #t) columns))
           (result ((rec fold (xs)
                      (if (null? xs) seed (push (car xs) (fold (cdr xs)))))
                    ,(if flip? 'b 'a))))
       (car (cdr result))))
  `(lambda (a) (lambda (b)
     (if ((rec shorter (pr)
            (if (null? (cdr pr)) #f
                (if (null? (car pr)) #t (shorter (cons (cdr (car pr)) (cdr (cdr pr)))))))
          (cons a b))
         ,(oriented #t) ,(oriented #f)))))

;; Another lowering of the same expressions, emitting Chez Scheme.
;; Scan increasing suffix lengths. A preceding-column value is already
;; updated. If a future read would cross the overwrite, carry the old
;; value in a register. All generated names and operators are internal.
(define (grid-rectangular-scheme p)
  (define lag? (and (member '(1 1) (grid-dependencies p)) #t))
  (define (orient flip?)
    (define (cell r? c?)
      (grid-render p flip? r? c?
        '((vector-ref rows (- m r)) (vector-ref cols (- n c)) r c)
        (lambda (dr dc)
          (cond [(zero? dr) '(vector-ref v (- c 1))]
                [(zero? dc) 'old]
                [else 'lag]))))
    `(let* ((rows ,(if flip? 'b 'a)) (cols ,(if flip? 'a 'b))
            (m (vector-length rows)) (n (vector-length cols))
            (v (make-vector (+ n 1) 0)))
       (let outer ((r 0))
         (let inner ((c 0) ,@(if lag? '((lag 0)) '()))
           (let ((old (vector-ref v c)))
             (vector-set! v c
               (if (= r 0)
                   (if (= c 0) ,(cell #f #f) ,(cell #f #t))
                   (if (= c 0) ,(cell #t #f) ,(cell #t #t))))
             (cond ((< c n) (inner (+ c 1) ,@(if lag? '(old) '())))
                   ((< r m) (outer (+ r 1)))
                   (else (vector-ref v n))))))))
  `(lambda (a b)
     (if (< (vector-length a) (vector-length b)) ,(orient #t) ,(orient #f))))
(define (verified-grid? p)
  (guard (ex [else #f])
    (let* ([defs (vector-ref p 1)] [eqs (grid-cases defs)] [deps (struct-reads eqs)])
      (and (pair? deps) (equal? p (vector 'grid defs eqs deps))
           (null? (free (core (grid-program p))))))))
(define (compile-grid p)
  (unless (verified-grid? p) (error 'compile-grid "inconsistent suffix plan"))
  ;; Reconstruct the plan from the checked source before producing code.
  (let* ([eqs (grid-cases (vector-ref p 1))]
         [code (grid-scheme (vector 'grid '() eqs (struct-reads eqs)))])
    (eval code (environment '(chezscheme)))))
(define (text-vector s) (list->vector (map char->integer (string->list s))))

;; A single diagonal dependency never leaves the starting diagonal.
;; Evaluate that path alone. Bind the predecessor once even when several
;; occurrences of the same subproblem appear in one cell.
(define (grid-diagonal? p) (equal? (grid-dependencies p) '((1 1))))
(define (grid-diagonal-program p)
  (define (cell a b)
    (grid-render p #f a b '((car xs) (car ys) i j) (lambda (dx dy) 'prev)))
  (define lengths? (or (index-occurs? 'i (grid-cell p)) (index-occurs? 'j (grid-cell p))))
  (define (boundary a b)
    (let ([t (cell a b)])
      (if lengths? t
          (struct-render t '((xs . xs) (ys . ys) (i size xs) (j size ys)) (lambda _ #f)))))
  (define (args x y i j)
    (if lengths? `(cons (cons ,x ,y) (cons ,i ,j)) `(cons ,x ,y)))
  `(let ((size (rec len (zs) (if (null? zs) 0 (+ 1 (len (cdr zs)))))))
     (lambda (a) (lambda (b)
       ((rec walk (pr)
          (let (,@(if lengths?
                       '((xs (car (car pr))) (ys (cdr (car pr))) (i (car (cdr pr))) (j (cdr (cdr pr))))
                       '((xs (car pr)) (ys (cdr pr)))))
            (if (null? xs)
                (if (null? ys) ,(boundary #f #f) ,(boundary #f #t))
                (if (null? ys) ,(boundary #t #f)
                    (let ((prev (walk ,(args '(cdr xs) '(cdr ys) '(- i 1) '(- j 1)))))
                      ,(cell #t #t))))))
        ,(args 'a 'b '(size a) '(size b)))))))
(load "lisp/structural/demand.ss")
(define (grid-program p)
  (case (grid-schedule p)
    [(diagonal) (grid-diagonal-program p)]
    [(single-path) (grid-path-program p)]
    [else (grid-rectangular-program p)]))
(define (grid-scheme p)
  (define (cell a b)
    (grid-render p #f a b '((vector-ref a k) (vector-ref b k) (- m k) (- n k))
                 (lambda (dx dy) 'prev)))
  (case (grid-schedule p)
    [(rectangle) (grid-rectangular-scheme p)]
    [(single-path) (grid-path-scheme p)]
    [else
     `(lambda (a b)
        (let* ((m (vector-length a)) (n (vector-length b)) (k (min m n))
               (seed (if (= m k)
                         (if (= n k) ,(cell #f #f) ,(cell #f #t))
                         ,(cell #t #f))))
          (let loop ((k (- k 1)) (prev seed))
            (if (< k 0) prev (loop (- k 1) ,(cell #t #t))))))]))
