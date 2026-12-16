(load "experiments.ss")
(load "lisp/branches/fixtures.ss")
(define (example name) (read-one (format "examples/~a.scm" name)))
(define (rejected? thunk) (guard (e [(discovery-miss? e) #t]) (thunk) #f))
(define (result f xs) (guest-result (guest-call f xs)))
(define trials 0)
(define (exercise src alphabet limit)
  (let* ([p (discover-branches src)] [original (structural-original p)] [code (plan-program p)])
    (assert (verified-branches? p))
    (let run ([xs '()] [n limit])
      (unless (equal? (result original xs) (result code xs))
        (error 'branches "failed differential test" xs (plan-report p)))
      (set! trials (+ trials 1))
      (unless (zero? n)
        (for-each (lambda (x) (run (cons x xs) (- n 1))) alphabet)))
    p))

;; Exact signed arithmetic, simultaneous updates and nonlinear siblings.
(define energy (exercise (example 'partition-energy) '(-2 0 3) 5))
(assert (= 2 (length (moments-basis (branch-proof energy)))))
(exercise (example 'subsequence-squares) '(0 1 9) 5)
(exercise (example 'mirrored-walk) '(-1 0 2) 4)
(exercise '(begin
             (define (advance xs u v)
               (if (pair? xs)
                   (let ((x (car xs)) (tail (cdr xs)))
                     (if (< x 1)
                         (+ (advance tail v u) (advance tail (+ x v) (* 2 u)))
                         (+ (advance tail (* u x) (- v x)) (advance tail u v))))
                   (+ (* u v) (* u u))))
             (define (q xs) (advance xs 1/2 -3))) '(-2 0 2) 4)
(exercise '(begin
             (define (f xs a) (if (null? xs) 0 (+ (f (cdr xs) (* a a)) (f (cdr xs) a))))
             (define (sum xs) (f xs 1))) '(0 1) 3)

;; Independent feasibility on separate paths cannot establish a joint fact.
(define boxes (exercise (example 'two-boxes) '(0 1 2) 5))
(assert (not (result (plan-program boxes) '(1))))
(assert (result (plan-program boxes) '(1 1)))
(define triple (exercise (example 'three-boxes) '(0 1 2) 4))
(assert (equal? (supports-groups (branch-proof triple)) '((0 1 2))))
(assert (equal? '(0 1 2 3) (map bitwise-bit-count (reverse (supports-basis (branch-proof triple))))))
(define win (exercise (example 'shift-window) '(0 1 2) 5))
(assert (not (branch-chain win)))
(assert (null? (supports-groups (branch-proof win))))
;; The source mentions one distinguished accumulator and two exchangeable
;; ones. Initial values need not respect the symmetry of the equations.
(define partial
  (exercise '(begin
               (define (f xs a b c)
                 (if (null? xs) (and (positive? a) (positive? b) (positive? c))
                     (let* ((ys (cdr xs)) (x (car xs)))
                       (or (f ys (+ a x) b (* c x)) (f ys a (+ b x) (* c x))))))
               (define (ready xs) (f xs 0 7 1))) '(0 1 3) 4))
(assert (equal? (supports-groups (branch-proof partial)) '((0 1))))
;; Unequal weights destroy arithmetic symmetry. The guest can still
;; discover a smaller representation after projecting to positivity.
(define weighted
  (exercise '(begin
               (define (split xs u v)
                 (if (null? xs) (positive? (* u v))
                     (or (split (cdr xs) (+ u (car xs)) v)
                         (split (cdr xs) u (+ v (* 2 (car xs)))))))
               (define (q xs) (split xs 0 0))) '(0 1 2) 4))
(assert (null? (supports-groups (branch-proof weighted))))
(assert (= 4 (length (supports-basis (branch-proof weighted)))))
(assert (and (branch-reduction weighted) (= 3 (atoms (branch-machine weighted)))))
(assert (= 3 (length (car (branch-chain weighted)))))
;; Independent source checks on the slow path, including signed data
;; that would make support-only evaluation unsound.
(for-each
  (lambda (p)
    (for-each (lambda (xs)
                (assert (equal? (result (structural-original p) xs) (result (plan-program p) xs))))
              '((-1 1 1) (1/2 3 2) (0.5 1.5 0)))) (list energy boxes triple win))
(printf "~s exhaustive guest comparisons plus out-of-domain fallbacks passed.~%" trials)

;; An all-or-nothing basis bound. A nonlinear action whose powers keep
;; growing must never escape as a certified finite solution.
(assert (rejected? (lambda () (discover-branches (allocation-source 8) 8))))
(define compact (discover-branches (allocation-source 8) 9))
(assert (= 9 (length (car (branch-chain compact)))))
(for-each
  (lambda (e) (assert (rejected? (lambda () (discover-branches e)))))
  '((begin (define (f xs n) (if (null? xs) n (+ (f xs n) (f (cdr xs) n)))) (define (q xs) (f xs 0)))
    (begin (define (f xs n) (if (null? xs) n (+ (f (cdr xs) (* n n)) (f (cdr xs) n)))) (define (q xs) (f xs 2)))
    (begin (define (f xs n) (if (null? xs) (positive? n) (f (cdr xs) (- n 1)))) (define (q xs) (f xs 2)))
    (begin (define (f xs n) (if (null? xs) n (f (cdr xs) (clock)))) (define (q xs) (f xs 2)))
    (begin (define (f xs n) (if (null? xs) n (if (< n 0) (f (cdr xs) n) (f (cdr xs) 0)))) (define (q xs) (f xs 2)))
    (begin (define (f xs n) (if (null? xs) n (f (cdr xs) (car (cdr xs))))) (define (q xs) (f xs 0)))))
;; Corrupt a transfer, a seed, a symmetry and a stride.
(define mr (branch-proof energy))
(assert (not (verify-moments (branch-description energy)
              (make-moments (moments-basis mr) '(0 0) (moments-rows mr)))))
(assert (not (verify-moments (branch-description energy)
              (make-moments (moments-basis mr) (moments-initial mr) (reverse (moments-rows mr))))))
(define sw (branch-proof win))
(define (modified machine groups)
  (make-supports (supports-basis sw) (supports-initial sw) machine (supports-labels sw) groups))
(assert (not (verify-support (branch-description win) (modified (supports-machine sw) '((0 1))))))
(assert (not (verify-support (branch-description win) (modified (cons 0 (cdr (supports-machine sw))) '()))))
(define bad-chain (vector-copy boxes))
(vector-set! bad-chain 5 (list (car (branch-chain boxes)) 2 '(op0 . 0) '(op1 . 0)))
(assert (not (verified-branches? bad-chain)))
(printf "Rejected invalid recurrences and damaged certificates, including a false symmetry.~%")
