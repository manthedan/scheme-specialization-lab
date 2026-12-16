;; Defunctionalized continuations. Each transition returns a new value.
;; Recursive functions rebind themselves at application, so there is no
;; cyclic environment or host procedure in a closure.
(define (start-core t env) (list 'ev t env '()))
(define (start e) (start-core (core e) '()))
(define (ev t env k) (list 'ev t env k))
(define (ret v k) (list 'return v k))
(define (stopped? state) (memq (car state) '(need done)))
(define (apply-value f x k)
  (unless (vector? f) (error 'apply-value "expected a function" f))
  (case (vector-ref f 0)
    [(closure)
     (let* ([t (vector-ref f 1)] [env (vector-ref f 2)]
            [self (if (cadr t) (cons (cons (cadr t) f) env) env)])
       (ev (cadddr t) (cons (cons (caddr t) x) self) k))]
    [(builtin)
     (let* ([name (vector-ref f 1)] [args (append (vector-ref f 2) (list x))])
       (cond [(< (length args) (arity name)) (ret (vector 'builtin name args) k)]
             [(request? name)
              (when (and (eq? name 'random) (not (and (fixnum? x) (positive? x))))
                (error 'random "bound must be a positive fixnum" x))
              (list 'need name x k)]
             [else (ret (perform name args) k)]))]
    [else (error 'apply-value "invalid function" f)]))

(define (step state)
  (case (car state)
    [(ev)
     (let ([t (cadr state)] [env (caddr state)] [k (cadddr state)])
       (if (symbol? t) (ret (lookup t env) k)
           (case (car t)
             [(quote) (ret (cadr t) k)]
             [(fun) (ret (vector 'closure t (restrict env (free t))) k)]
             [(if) (ev (cadr t) env
                       (cons (list 'branch (caddr t) (cadddr t)
                                   (restrict env (union (free (caddr t)) (free (cadddr t))))) k))]
             [(prim) (ev (cadr t) env (cons '(primitive) k))]
             [(app) (ev (cadr t) env
                        (cons (list 'operator (caddr t) (restrict env (free (caddr t)))) k))]
             [else (error 'step "bad core form" t)])))]
    [(return)
     (let ([v (cadr state)] [k (caddr state)])
       (if (null? k) (list 'done v)
           (let ([frame (car k)] [tail (cdr k)])
             (case (car frame)
               [(branch) (ev (if v (cadr frame) (caddr frame)) (cadddr frame) tail)]
               [(primitive) (arity v) (ret (vector 'builtin v '()) tail)]
               [(operator) (ev (cadr frame) (caddr frame) (cons (list 'argument v) tail))]
               [(argument) (apply-value (cadr frame) v tail)]
               [else (error 'step "bad frame" frame)]))))]
    [(need done) state]
    [else (error 'step "bad state" state)]))

(define (advance state . limit)
  (let loop ([s state] [fuel (and (pair? limit) (car limit))])
    (if (or (stopped? s) (and fuel (zero? fuel))) s
        (loop (step s) (and fuel (- fuel 1))))))

(define (answer state value)
  (unless (eq? (car state) 'need) (error 'answer "no pending request" state))
  (unless (case (cadr state)
            [(input clock) (real? value)]
            [(read-file) (string? value)]
            [(random) (and (fixnum? value) (<= 0 value) (< value (caddr state)))]
            [(trace) (equal? value (caddr state))])
    (error 'answer "wrong response type or range" (cadr state) value))
  (ret value (cadddr state)))

(define (portable? obj)
  (cond [(pair? obj) (and (portable? (car obj)) (portable? (cdr obj)))]
        [(vector? obj) (for-all portable? (vector->list obj))]
        [else (or (null? obj) (symbol? obj) (scalar? obj))]))

(define (checkpoint path state)
  (unless (portable? state) (error 'checkpoint "local value still live" path))
  (let ([tmp (string-append path ".new")])
    (call-with-output-file tmp
      (lambda (out)
        (parameterize ([print-graph #t])
          (write (list 'lisp-image 1 state) out) (newline out)))
      'replace)
    (rename-file tmp path)))

(define (restore path)
  (let ([record (call-with-input-file path read)])
    (unless (and (list? record) (= (length record) 3)
                 (eq? 'lisp-image (car record)) (eqv? 1 (cadr record))
                 (memq (car (caddr record)) '(ev return need done)))
      (error 'restore "unsupported image" path))
    (caddr record)))

;; A tape consists of (operation payload answer) triples. Both the
;; operation and its argument must match, including paths and bounds.
(define (record-run state world)
  (let loop ([s (advance state)] [events '()])
    (if (eq? 'done (car s)) (list (cadr s) (reverse events))
        (let ([result (world (cadr s) (caddr s))])
          (loop (advance (answer s result))
                (cons (list (cadr s) (caddr s) result) events))))))

(define (replay state events)
  (let loop ([s (advance state)] [tape events])
    (cond [(eq? 'done (car s))
           (unless (null? tape) (error 'replay "unused events" tape))
           (cadr s)]
          [(or (null? tape) (not (equal? (list (cadr s) (caddr s)) (list-head (car tape) 2))))
           (error 'replay "event mismatch" (cadr s) (caddr s))]
          [else (loop (advance (answer s (caddar tape))) (cdr tape))])))

(define (world time files roll inputs)
  (lambda (op arg)
    (define (find table)
      (cond [(assoc arg table) => cdr] [else (error 'world "missing binding" arg)]))
    (case op
      [(clock) time] [(read-file) (find files)] [(random) roll]
      [(input) (find inputs)] [(trace) arg]
      [else (error 'world "unknown request" op)])))

;; Opt in explicitly. Only mapped virtual names may access real files.
(define (live-world paths inputs)
  (lambda (op arg)
    (case op
      [(clock) (date-hour (current-date))]
      [(random) (random arg)]
      [(read-file)
       (let ([path (assoc arg paths)])
         (unless path (error 'live-world "unmapped file" arg))
         (call-with-input-file (cdr path) get-string-all))]
      [else ((world #f '() #f inputs) op arg)])))
