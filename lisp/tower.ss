(define self-source (read-one "lisp/self.scm"))
(define identity-hook '(lambda (v) v))
(define plain-hook '(lambda (op) (prim op)))

;; Forward differentiation. A value is (primal . tangent).
(define dual-literal '(lambda (v) (if (number? v) (cons v 0) v)))
(define dual-arithmetic
  '(lambda (op)
     (if (eq? op '+)
         (lambda (a) (lambda (b) (cons (+ (car a) (car b)) (+ (cdr a) (cdr b)))))
         (if (eq? op '-)
             (lambda (a) (lambda (b) (cons (- (car a) (car b)) (- (cdr a) (cdr b)))))
             (if (eq? op '*)
                 (lambda (a)
                   (lambda (b)
                     (cons (* (car a) (car b))
                           (+ (* (car a) (cdr b)) (* (cdr a) (car b))))))
                 (if (eq? op '/)
                     (lambda (a)
                       (lambda (b)
                         (cons (/ (car a) (car b))
                               (/ (- (* (cdr a) (car b)) (* (car a) (cdr b)))
                                  (* (car b) (car b))))))
                     (if (eq? op '<)
                         (lambda (a) (lambda (b) (< (car a) (car b))))
                         (if (eq? op '=)
                             (lambda (a) (lambda (b) (= (car a) (car b))))
                             (prim op)))))))))

;; Time and file data are constants with respect to the input. Each
;; numeric input receives a unit tangent (a shared directional seed).
(define dual-hook
  `(lambda (op)
     (if (eq? op 'input) (lambda (k) (cons (input k) 1))
         (if (eq? op 'clock) (lambda (ignored) (cons (clock) 0))
             (if (eq? op 'random) (lambda (bound) (cons (random (car bound)) 0))
                 (if (eq? op 'parse) (lambda (s) (cons (parse s) 0))
                     (if (eq? op 'trace)
                         (lambda (a) (cons (trace (car a)) (cdr a)))
                         (,dual-arithmetic op))))))))

(define trace-hook
  '(lambda (op)
     (let ((wrap (lambda (a) (lambda (b) (trace (((prim op) a) b))))))
       (if (eq? op '+) wrap
           (if (eq? op '*) wrap
               (if (eq? op '-) wrap (if (eq? op '/) wrap (prim op))))))))

(define (layer term mode)
  (let* ([literal (if (eq? mode 'dual) dual-literal identity-hook)]
         [resolve (case mode
                    [(plain) plain-hook] [(dual) dual-hook] [(trace) trace-hook]
                    [else (error 'layer "unknown semantics" mode)])]
         [evaluator (core `(let ((literal ,literal) (resolve ,resolve)) ,self-source))]
         [input (if (eq? mode 'dual) (core '(cons x 1)) 'x)])
    `(app (app ,evaluator (quote ,term)) (fun #f key ,input))))

;; Modes are listed from the innermost interpreter out. Only x may be free.
(define (tower expr modes)
  (let ([t (core expr)])
    (unless (null? (remq 'x (free t))) (error 'tower "unexpected free names" (free t)))
    (when (memq 'dual (if (null? modes) '() (cdr modes)))
      (error 'tower "put dual numbers at the innermost level"))
    (fold-left layer t modes)))

(define (tower-start term value)
  (start-core term (list (cons 'x value))))
