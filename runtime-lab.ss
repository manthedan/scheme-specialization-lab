(load "experiments.ss")
(load "lisp/runtime/invariants.ss")
(load "lisp/runtime/answers.ss")
(load "lisp/runtime/execute.ss")
(define coupled-walk (read-one "examples/coupled-walk.scm"))
(define calibrated-walk (read-one "examples/calibrated-walk.scm"))

;; A guest caller maps a single procedure over a batch. The argument
;; lists can share tails, as in a persistent list with many prefix edits.
(define (live-batch-start site inputs)
  (let ([driver (core '(lambda (query)
                         (rec each (more)
                           (if (null? more) '()
                               (cons (query (car more)) (each (cdr more)))))))])
    (start-core (list 'app (list 'app driver (live-site-program site)) (list 'quote inputs)) '())))
(define (live-batch source inputs mode)
  (let ([site (prepare-live source)])
    (live-execute site (live-batch-start site inputs) mode
      (lambda args (error 'live-batch "unexpected request" args)) 16)))

;; Independent arithmetic oracle for the coupled example. For the two
;; items x and 3-x, a-b becomes zero on all four paths. Their mean
;; square is (2 + (2-x)^2)^2 + x^2 + (3-x)^2. Every further signed item
;; adds its own square to that mean, and doubles the population.
(define (coupled-input x tail) (cons x (cons (- 3 x) tail)))
(define (coupled-answer x tail)
  (define (sq a) (* a a))
  (* (expt 2 (+ 2 (length tail)))
     (+ (sq (+ 2 (sq (- 2 x)))) (sq x) (sq (- 3 x)) (apply + (map sq tail)))))
(define (distinct-prefixes n)
  (map (lambda (i) (* 10 (+ i 1))) (iota n)))
