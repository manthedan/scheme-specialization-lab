(load "experiments.ss")
;; Hold the code and the input fixed across stages. Setup and execution
;; have different units of reuse, so record them separately.
(define (timed f . args) (measure (apply guest-call f args) morning '=))
(define boot (timed guest-mix mix-source mix-source))
(define generator (unary-program (car boot)))
(define regen (timed generator mix-source))
(assert (equal? (car boot) (car regen)))
(define generated (timed generator order-language))
(define direct (timed guest-mix mix-source order-language))
(assert (equal? (car generated) (car direct)))
(assert (equal? (car generated) (force order-compiler)))
(define compiler (unary-program (car generated)))
(printf "Generator reproduces its syntax. Bootstrap ~s steps, regeneration ~s.~%" (cadr boot) (cadr regen))
(printf "Build the order compiler via mix ~s steps, via generator ~s.~%" (cadr direct) (cadr generated))
(define expr '(< wanted value))
(define by-mix (timed guest-mix order-language expr))
(define by-compiler (timed compiler expr))
(assert (equal? (car by-mix) (car by-compiler)))
(assert (equal? (car by-compiler) (order-body expr)))
(printf "Compile ~s via mix ~s steps, via generated compiler ~s.~%" expr (cadr by-mix) (cadr by-compiler))
(define (compare-order t)
  (let* ([code (order-body t)] [tests (map (lambda (v) (cons 1 v)) '(0 1 2))]
         [slow (map (lambda (pair) (timed (binary-program order-language) t pair)) tests)]
         [fast (map (lambda (pair) (timed (unary-program code) pair)) tests)])
    (assert (equal? code (car (timed compiler t))))
    (assert (equal? (map car slow) (map car fast)))
    (list (apply + (map cadr slow)) (apply + (map cadr fast)))))
(printf "Three abstract cases, interpreted and specialized steps ~s.~%" (compare-order expr))
(printf "Residual test ~s. Equality counterexample (query nearer farther) ~s.~%"
        (car by-compiler) (forget-counterexample (order-table (order-body '(= wanted value)))))
(define (words n)
  (if (zero? n) '(())
      (let ([tails (words (- n 1))])
        (cons '() (apply append (map (lambda (v) (map (lambda (xs) (cons v xs)) tails)) '(0 1 2)))))))
(define cases (words 5))
(define checked 0)
;; Every Boolean function of one weak comparison. No hand-picked
;; whitelist. Check accepted tests against the original at all ties.
(for-each
  (lambda (mask)
    (let* ([table (map (lambda (i) (bitwise-bit-set? mask i)) '(0 1 2))]
           [t `(if (< value wanted) ,(car table) (if (= wanted value) ,(cadr table) ,(caddr table)))]
           [witness (forget-counterexample table)]
           [src `(begin
                   (define (seek rest wanted dist)
                     (if (null? rest) -1
                         (let ((value (car rest)))
                           (if ,t (+ (* value 10) dist) (seek (cdr rest) wanted (+ 1 dist))))))
                   (define (answers xs)
                     (if (null? xs) xs (cons (seek (cdr xs) (car xs) 1) (answers (cdr xs))))))]
           [p (guard (e [(discovery-miss? e) #f]) (discover-frontier src))])
      (compare-order t)
      (assert (equal? (order-table (order-body t)) table))
      (assert (eq? (not p) (and witness #t)))
      (when p
        (let ([original (structural-original p)] [code (frontier-program p)])
          (for-each
            (lambda (xs)
              (assert (equal? (guest-result (guest-call original xs)) (guest-result (guest-call code xs))))
              (set! checked (+ checked 1))) cases)))))
  (iota 8))
(printf "All 8 order predicates checked, ~s exhaustive first-hit comparisons passed.~%" checked)

;; Specialize the proof itself. The input is a complete truth table
;; supplied later. The static semantics include the particular witness
;; returned by the reference search, not only its yes/no answer.
(define (decision-tree classify)
  (define (build slots facts)
    (if (null? slots)
        (list 'leaf (classify (map (lambda (s) (cdr (assq s facts))) '(below equal above))))
        (let* ([name (car slots)]
               [yes (build (cdr slots) (cons (cons name #t) facts))]
               [no (build (cdr slots) (cons (cons name #f) facts))])
          (if (equal? yes no) yes (list name yes no)))))
  (build '(equal below above) '()))
(define proof-language (read-one "lisp/structural/certificate.scm"))
(define decision (decision-tree forget-counterexample))
(define proof-compiler (guest-result (guest-call generator proof-language)))
(define fast-check (guest-result (guest-call (unary-program proof-compiler) decision)))
(assert (equal? fast-check (mix proof-language decision)))
(define (valid-witness? table w)
  (define (hit? q x) (cond [(< x q) (car table)] [(> x q) (caddr table)] [else (cadr table)]))
  (let ([q (car w)] [n (cadr w)] [f (caddr w)])
    (and (not (hit? n f)) (hit? q f) (not (hit? q n)))))
(define (check-table table)
  (let* ([expected (forget-counterexample table)]
         [residual (timed (unary-program fast-check) table)]
         [interpreted (timed (binary-program proof-language) decision table)])
    (assert (equal? expected (car residual)))
    (assert (equal? expected (car interpreted)))
    (when expected (assert (valid-witness? table expected)))
    (list (cadr interpreted) (cadr residual))))
(define verified-tables
  (map (lambda (i) (check-table (map (lambda (j) (bitwise-bit-set? i j)) '(0 1 2)))) (iota 8)))
(printf "Compiled law over (below equal above), #f means safe.~%")
(pretty-print (one-input fast-check))
(printf "All 8 certificates identical. Interpreted tree ~s steps, residual checker ~s.~%"
        (apply + (map car verified-tables)) (apply + (map cadr verified-tables)))
