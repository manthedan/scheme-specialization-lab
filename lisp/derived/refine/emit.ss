;; Emit guest Scheme, including the table, collision validation and
;; sharing. Bindings thread a single persistent table through strict
;; evaluation. Pure subtrees incur no state-passing overhead.
(define (rf-code eqs jobs)
  (define salt (length eqs))
  (define counter 0)
  (define (fresh)
    (set! counter (add1 counter)) (rf-name 'tmp counter))
  (define (job f) (find (lambda (p) (= f (rf-field p 'function))) jobs))
  (define (name f) (rf-name 'f f))
  (define (emit-body e)
    (define (value t done)
      (cond [(not (pair? t)) (done t)]
            [(eq? (car t) 'bind)
             (value (caddr t)
               (lambda (v) `(let ((,(cadr t) ,v)) ,(value (cadddr t) done))))]
            [(eq? (car t) 'call)
             (let* ([f (caddr t)] [j (job f)] [v (fresh)]
                    [flag (if j (list (and (memv (cadr t) (rf-field j 'sites)) #t)) '())])
               (arguments (cadddr t)
                 (lambda (args)
                   `(let ((,v (,(name f) ,@args ,@flag memo)) (memo (cdr ,v))) ,(done (list 'car v))))))]
            [(eq? (car t) 'if)
             (value (cadr t)
               (lambda (q)
                 (let ([v (fresh)])
                   `(let ((,v (if ,q ,(emit-body (caddr t)) ,(emit-body (cadddr t))))
                          (memo (cdr ,v))) ,(done (list 'car v))))))]
            [else (arguments (cdr t) (lambda (xs) (done (cons (car t) xs))))]))
    (define (arguments xs done)
      (if (null? xs) (done '())
          (value (car xs) (lambda (v) (arguments (cdr xs) (lambda (ys) (done (cons v ys))))))))
    (case (and (pair? e) (car e))
      [(if) (value (cadr e) (lambda (q) `(if ,q ,(emit-body (caddr e)) ,(emit-body (cadddr e)))))]
      [(bind) (value (caddr e) (lambda (v) `(let ((,(cadr e) ,v)) ,(emit-body (cadddr e)))))]
      [else (value e (lambda (v) `(cons ,v memo)))]))
  (define (memoize j args body)
    (define id (rf-field j 'function))
    (define vars (rf-pick args (rf-field j 'guard)))
    (define index
      (fold-left (lambda (e x) (if (equal? e 0) x `(+ (* ,e radix) ,x)))
                 0 (rf-pick args (rf-field j 'key))))
    (define address `(+ ,id (* ,salt ,index)))
    ;; Any two addresses may collide, even across procedures. Check
    ;; the procedure tag and ALL varying, semantically live operands.
    (define tag (cons id vars))
    (define (hit? xs cell)
      (if (null? xs) #t `(if (= ,(car xs) (car ,cell)) ,(hit? (cdr xs) (list 'cdr cell)) #f)))
    (define (record xs) (if (null? xs) '(car out) (list 'cons (car xs) (record (cdr xs)))))
    (define payload (fold-left (lambda (t x) (list 'cdr t)) 'saved tag))
    `(let ((compute (lambda (ignored) ,body)))
       (if cache
           (let ((key ,address) (saved (hash-get memo key #f)))
             (if (if saved ,(hit? tag 'saved) #f)
                 (cons ,payload memo)
                 (let ((out (compute 0)))
                   (cons (car out) (hash-put (cdr out) key ,(record tag))))))
           (compute 0))))
  (define (binding d)
    (let* ([f (car d)] [args (cadr d)] [j (job f)] [body (emit-body (caddr d))]
           [params (append (cdr args) (if j '(cache memo) '(memo)))])
      (list (name f) `(rec ,(name f) (,(car args))
                        ,(fold-right (lambda (v b) `(lambda (,v) ,b))
                                     (if j (memoize j args body) body) params)))))
  (define entry (sub1 (length eqs)))
  `(lambda (input)
     (let ((data (list->array input)) (size (array-length data)) (radix 1000003)
           ,@(map binding eqs))
       (car (,(name entry) 0 ,@(if (job entry) '(#f) '()) (empty-hash))))))
