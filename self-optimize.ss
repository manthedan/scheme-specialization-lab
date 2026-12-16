;; Companion experiment for PAPER.md. Everything measured below runs
;; in the same CEK. Host collapse is separate from guest execution.
(load "experiments.ss")
(define (sample term value)
  (measure (tower-start term value) (lambda args (error 'sample "unexpected effect" args)) '=))
;; Count pre-existing immediate identity calls in a separate trace.
;; This simple predictor need not be exact when cleanup exposes a new
;; identity. Check its prediction on the specified workloads only.
(define (identity-app? e)
  (and (pair? e) (eq? (car e) 'app)
       (let ([f (cadr e)])
         (and (pair? f) (eq? (car f) 'fun) (not (cadr f)) (eq? (caddr f) (cadddr f))))))
(define (identity-visits t input)
  (let loop ([s (tower-start t input)] [n 0])
    (if (stopped? s) n
        (loop (step s)
            (if (and (eq? 'ev (car s)) (identity-app? (cadr s))) (+ n 1) n)))))
(define (check-cost rows source input)
  (let ([calls (identity-visits source input)])
    (assert (= (- (cadadr rows) (cadr (caddr rows))) (* 5 calls)))
    calls))
(define (execute term value) (car (sample term value)))
(define (save name value)
  (call-with-output-file (format "out/self-~a.scm" name)
    (lambda (port) (write value port) (newline port)) 'replace))
(define boot (measure (guest-call guest-mix mix-source mix-source) morning '=))
(define g (car boot))
(assert (equal? g (mix mix-source mix-source)))
(define generator `(,(unary-program g) x))
(define cleaner `(,(read-one "lisp/reflection/identity.scm") x))
(define (layers expr n) (tower expr (make-list n 'plain)))
(define (residual expr n) (core (collapse (layers expr n))))
(define G0 (residual generator 2))
(define C0 (residual cleaner 2))
(define self-run (sample C0 C0))
(define C1 (car self-run))
(define G1 (execute C1 G0))
(assert (equal? C1 (execute C1 C0)))
(assert (equal? C1 (execute C1 C1)))
(assert (equal? G1 (execute C1 G1)))
(assert (equal? g (execute G1 mix-source)))
(printf "Guest bootstrap ~s. Self-cleanup ~s. Generator regeneration verified.~%" (cadr boot) (cadr self-run))

;; Leave the language unknown during collapse. Compare the residual trees
;; themselves with the zero- and one-layer controls before using a fixture.
(printf "Layers / original CEK / collapsed / cleaned, generating the order compiler~%")
(for-each
  (lambda (depth)
    (assert (equal? C0 (residual cleaner depth)))
    (assert (equal? G0 (residual generator depth)))
    (let ([rows (map (lambda (t) (sample t order-language)) (list (layers generator depth) G0 G1))])
      (assert (for-all (lambda (r) (equal? (car r) (mix mix-source order-language))) rows))
      (printf "~s ~s~%" depth (map cadr rows))))
  '(0 1 2))

;; Compare staging orders under the same host budget. Here x is still
;; the language definition, but the tower encloses mix with its own source
;; fixed instead of the precomputed generator. Only catch the fuel limit.
(define (fused depth)
  (guard (ex [(and (who-condition? ex) (eq? (condition-who ex) 'collapse)
                   (message-condition? ex)
                   (string=? (condition-message ex)
                             "static evaluation limit reached (possibly dynamic recursion)"))
              'limit])
    (let ([term (residual `(,guest-mix ',mix-source x) depth)])
      (assert (equal? (execute term order-language) (mix mix-source order-language)))
      (assert (equal? (execute term mix-source) g))
      'ok)))
(printf "Fused specialization at depths 0, 1, 2 under default fuel ~s~%" (map fused '(0 1 2)))

(printf "Clean target / (direct collapsed self-cleaned) / identity calls~%")
(for-each
  (lambda (label target answer)
    (let ([rows (map (lambda (t) (sample t target)) (list (core cleaner) C0 C1))])
      (assert (for-all (lambda (r) (equal? (car r) answer)) rows))
      (printf "~a ~s ~s~%" label (map cadr rows) (check-cost rows C0 target))))
  '(cleaner generator) (list C0 G0) (list C1 G1))
(save 'cleaner C1)
(save 'generator G1)

;; An independent, small residual-code check. A successful candidate must
;; preserve the exact compiler and program syntax, followed by value checks.
(define (compiler label language)
  (let* ([reference (mix mix-source language)]
         [rows (map (lambda (t) (sample t language)) (list (core generator) G0 G1))])
    (assert (for-all (lambda (r) (equal? reference (car r))) rows))
    (printf "~a ~s ~s~%" label (map cadr rows) (check-cost rows G0 language))
    (unary-program (car (caddr rows)))))
(define (check-program language compile program cases expected)
  (let* ([code (guest-result (guest-call compile program))]
         [fast (unary-program code)] [slow (binary-program language)])
    (assert (equal? code (mix language program)))
    (for-each
      (lambda (v)
        (let ([answer (expected v)])
          (assert (equal? answer (guest-result (guest-call fast v))))
          (assert (equal? answer (guest-result (guest-call slow program v)))))) cases)
    code))
(printf "Interpreter / (direct collapsed cleaned) / identity calls~%")
(compiler 'specializer mix-source)
(check-program interpreter (compiler 'closures interpreter)
               (compose (affine 3 1) (affine 2 5)) '(-2 1/2 4) (lambda (v) (+ (* v 6) 16)))
(check-program order-language (compiler 'order order-language) '(< wanted value)
               '((1 . 2) (1 . 1) (2 . 0)) (lambda (v) (< (car v) (cdr v))))
(define proof (read-one "lisp/structural/certificate.scm"))
(define (words alphabet n)
  (if (zero? n) '(())
      (let ([tails (words alphabet (- n 1))])
        (apply append (map (lambda (x) (map (lambda (xs) (cons x xs)) tails)) alphabet)))))
(check-program proof (compiler 'proof proof)
               '(equal (below (leaf #f) (above (leaf #f) (leaf (0 1 0)))) (leaf #f))
               (words '(#t #f) 3) forget-counterexample)
(check-program ai-language (compiler 'transfers ai-language)
               '(dispatch (swap (0 . 2) (1 . 1))) '((swap . 0) (swap . 1) (swap . 2) (swap . 3))
               (lambda (v) (list-ref '(0 2 1 3) (cdr v))))
(define monitor (read-one "lisp/reflection/monitor.scm"))
(define compile-monitor (compiler 'monitor monitor))
(define streams (apply append (map (lambda (k) (words '(-1 0 1 2) k)) (iota 6))))
(define policy '(always (or (< reading 1) (= reading 2))))
(define residual-monitor
  (check-program monitor compile-monitor policy streams
                 (lambda (xs) (for-all (lambda (x) (or (< x 1) (= x 2))) xs))))
(check-program monitor compile-monitor '(eventually (and (< 0 reading) (< reading 2))) streams
               (lambda (xs) (exists (lambda (x) (= x 1)) xs)))
(save 'monitor residual-monitor)
(printf "~s monitor comparisons. Residual of ~s~%" (* 2 (length streams)) policy)
(write residual-monitor) (newline)

;; Refuse to rewrite quoted syntax. Check recursive binders, metadata,
;; one evaluation per effect, order of effects and the unchosen branch.
(define (clean term) (execute C1 term))
(define identity-call (core '((lambda (v) v) (trace x))))
(assert (equal? (clean identity-call) (core '(trace x))))
(assert (equal? (clean (core '((lambda (x) ((lambda (y) y) x)) (trace 4))))
                (core '(trace 4))))
(define rec-call (core '((rec f (v) v) (trace 4))))
(assert (equal? rec-call (clean rec-call)))
(for-each (lambda (t) (assert (equal? t (clean t))))
          (list (list 'quote identity-call) (core '(rec recur (v) v))
                '(fun #f v v (-> Num Num () Persistent))
                (core '((lambda (v) x) (trace x)))))
(let* ([e (core '(if (< x 0) (trace -1)
                      ((lambda (v) v) (+ ((lambda (w) w) (trace 3)) (trace 7)))))]
       [result (lambda (t x) (record-run (tower-start t x) morning))])
  (for-each (lambda (x) (assert (equal? (result e x) (result (clean e) x)))) '(-1 0 1)))
(printf "Guest cleanup and effect checks passed.~%")
