(load "runtime-lab.ss")

(define (miss? thunk) (guard (e [(discovery-miss? e) #t]) (thunk) #f))
(define (compare-run source xs)
  (let* ([ref (live-run source xs 'plain)] [r (live-run source xs 'adaptive)])
    (unless (equal? (live-result-value ref) (live-result-value r))
      (error 'runtime "wrong specialization" xs source (live-result-reports r)))
    r))
(define trials 0)
(define (exercise source alphabet depth)
  (let ([site (prepare-live source)])
    (let run ([xs '()] [n depth])
      (let* ([s (live-start site xs)] [ref (guest-result s)]
             [out (live-execute site s 'adaptive morning 16)])
        (unless (equal? ref (live-result-value out))
          (error 'runtime "differential test" source xs ref out))
        (set! trials (+ trials 1)))
      (unless (zero? n)
        (for-each (lambda (x) (run (cons x xs) (- n 1))) alphabet)))))

;; Neither ordinary moment closure nor a proof at the entry handles
;; these nonlinear updates. The initial search is independent of the tail.
(for-each
  (lambda (src)
    (assert (miss? (lambda () (discover-branches src))))
    (assert (zero? (live-result-builds (live-run src '(1 2 1 1) 'static)))))
  (list coupled-walk calibrated-walk))
(define short '(1 2 1 2 3 0 1 2))
(define plain (live-run coupled-walk short 'plain))
(assert (= (live-result-steps plain)
           (cadr (measure (live-start (prepare-live coupled-walk) short) morning '+))))
(define dynamic-run (compare-run coupled-walk short))
(assert (= 8448 (live-result-value dynamic-run)))
(assert (= 1 (live-result-builds dynamic-run)))
(assert (= 2 (live-result-switches dynamic-run) (live-result-inferred dynamic-run)))
(assert (equal? (list-head (car (live-result-reports dynamic-run)) 2) '(3 (6 6))))
(define switch-run (live-run coupled-walk short 'switch))
(assert (= 8448 (live-result-value switch-run)))
(assert (= 4 (live-result-switches switch-run)))
(assert (< (live-result-steps dynamic-run) (live-result-steps switch-run) (live-result-steps plain)))
(for-each
  (lambda (budget)
    (let ([r (live-run coupled-walk short 'adaptive budget)])
      (assert (= budget (live-result-probes r)))
      (assert (zero? (live-result-switches r)))
      (assert (= (live-result-steps r) (live-result-steps plain)))))
  '(0 1 2))
(let ([r (compare-run coupled-walk (make-list 9 1))])
  (assert (= 16 (live-result-probes r)))
  (assert (zero? (live-result-builds r))))
(let* ([xs (append (make-list 7 1) '(2 1 1 1 1))] [r (compare-run coupled-walk xs)])
  (assert (= 9 (caar (live-result-reports r))))
  (assert (= 254 (live-result-inferred r))))
(let* ([tail (make-list 4094 1)] [r (live-run coupled-walk (coupled-input 1 tail) 'adaptive)])
  (assert (= (* 4108 (expt 2 4096)) (live-result-value r)))
  (assert (< (live-result-steps r) (* 400 4096))))

;; Check the certificate directly. A candidate that contains the observed
;; point but breaks on the next input, and a false transfer, must both fail.
(let* ([m (read-branches coupled-walk)] [p '(6 6)] [space (live-hull m p)]
       [proof (live-prove m p space 32)] [mom (live-proof-moments proof)]
       [bad-space (make-live-space '(0) (list (pvar 'v0) (pconst 6)))]
       [bad-mom (make-moments (moments-basis mom) (moments-initial mom) '((()) (())))])
  (assert (verified-live? m p proof))
  (assert (live-member? m space '(-5 -5)))
  (assert (not (live-member? m space '(6 7))))
  (assert (live-member? m bad-space p))
  (assert (not (verified-live? m p (make-live-proof bad-space mom))))
  (assert (not (verified-live? m p (make-live-proof space bad-mom))))
  (assert (not (verified-live? m '(6 7) proof))))
(assert (miss? (lambda () (prepare-live
  '(begin (define (f xs a) (if (null? xs) a (f (cdr xs) (trace a))))
          (define (q xs) (f xs 1)))))))
(assert (miss? (lambda () (prepare-live (read-one "examples/three-boxes.scm")))))

;; Equal accumulators for a long observed prefix do not imply induction.
;; The other conditional arm must be considered even on an all-zero run.
(define accidental
  '(begin
     (define (f xs a b)
       (if (null? xs) (* a a)
           (let ((tail (cdr xs)) (x (car xs)))
             (if (= x 0) (+ (f tail a b) (f tail b a))
                 (+ (f tail (+ (* a a) x) b) (f tail (- (* a a) x) b))))))
     (define (q xs) (f xs 0 0))))
(assert (zero? (live-result-builds (compare-run accidental '(0 0 0 0 0 0 0)))))
(assert (zero? (live-result-builds (compare-run accidental '(0 0 0 0 0 1 2)))))
;; Only one of two children is in the invariant. The other must keep
;; interpreting, including after the successful version has been cached.
(define mixed
  '(begin
     (define (branch xs a b)
       (if (null? xs) (* b b)
           (let* ((d (- a b)) (rest (cdr xs)))
             (+ (branch rest a a) (branch rest (+ b (* d d)) b)))))
     (define (q xs) (branch xs 1 0))))
(let ([r (compare-run mixed (make-list 8 1))])
  (assert (= 255 (live-result-value r)))
  (assert (= 7 (live-result-switches r)))
  (assert (= 0 (live-result-inferred r))))
(define conditional
  '(begin
     (define (scan xs u v)
       (if (pair? xs)
           (let ((x (car xs)) (tail (cdr xs)))
             (if (< x 1) (+ (scan tail v u) (scan tail (+ x v) (* 2 u)))
                 (+ (scan tail (* u x) (- v x)) (scan tail u v))))
           (+ (* u v) (* u u))))
     (define (q xs) (scan xs 1/2 -3))))
(exercise conditional '(-2 0 2) 4)
(exercise coupled-walk '(-1 0 1 2) 5)
(exercise calibrated-walk '(-2 0 1 2 3) 4)

;; Neither the rank nor the number of remaining coordinates is fixed.
;; The quartic needs three independent calls. The second program learns
;; a bilinear answer on an invariant plane in three dimensions.
(define higher
  '(begin
    (define (split zs pos other)
      (if (null? zs) (let ((p (* pos pos))) (* p p))
          (let* ((x (car zs)) (d (- pos other)) (u (+ pos (* d d))) (v (+ other (* x d))))
            (+ (split (cdr zs) (+ u x) (+ v x)) (split (cdr zs) (- u x) (- v x))))))
    (define (q zs) (split zs 1 0))))
(define two-axis
  '(begin
    (define (split zs a b d)
      (if (null? zs) (* a b)
          (let* ((x (car zs)) (u (+ a (* d d))) (t (* (* d d) (- 2 x))))
            (+ (split (cdr zs) (+ u x) (+ b 1) t) (split (cdr zs) (- u x) (- b 1) t)))))
    (define (q zs) (split zs 1 0 1))))
(let ([r (compare-run higher '(1 2 3 4 5 6))])
  (assert (= 3 (live-result-switches r)))
  (assert (= 1 (live-result-inferred r)))
  (assert (= 282752 (guest-result (guest-call (live-result-residual r) '(0 0))))))
(let ([r (compare-run two-axis '(1 2 3 4 5 6))])
  (assert (= 2 (live-result-switches r) (live-result-inferred r)))
  (assert (= (+ 288 (* 16 7 -5)) (guest-result (guest-call (live-result-residual r) '(7 -5 0))))))

;; Span membership can hold at partial rank. The zero answer is a hit.
(assert (= 0 (live-interpolate '((0 1 1 0)) '(4 4))))
(assert (not (live-interpolate '((0 1 1 0)) '(4 3))))
(let* ([xs '(3 -2 1 1)] [r (compare-run calibrated-walk xs)])
  (assert (= 0 (live-result-value r)))
  (assert (= 3 (live-result-inferred r))))
;; Different gains, same suffix, different maps. The sample guard must
;; check version identity as well as suffix identity.
(let* ([tail (list 1 2 3 4)]
       [inputs (map (lambda (p) (append p tail)) '((0 1) (-2 3) (3 -2) (-2 3)))]
       [r (live-batch calibrated-walk inputs 'adaptive)])
  (assert (= 3 (live-result-builds r)))
  (assert (equal? (live-result-value r) (live-result-value (live-batch calibrated-walk inputs 'plain)))))
;; Equal lengths, distinct tails. Alternating tails evict the last sample.
(let* ([a (list 1 2 3)] [b (list 9 8 7)]
       [inputs (map (lambda (tail) (coupled-input 1 tail)) (list a b a))]
       [r (live-batch coupled-walk inputs 'adaptive)])
  (assert (= 6 (live-result-switches r)))
  (assert (equal? (live-result-value r) (live-result-value (live-batch coupled-walk inputs 'plain)))))
;; Log actual entry points with interpolation disabled. All 384 differ.
(let* ([tail (list -1 2 3 4)] [queries (distinct-prefixes 96)]
       [inputs (map (lambda (x) (coupled-input x tail)) queries)]
       [answers (map (lambda (x) (coupled-answer x tail)) queries)]
       [seen '()] [record (lambda (old next)
                            (let ([a (lookup 'a (caddr old))])
                              (assert (eq? tail (lookup 'xs (caddr old))))
                              (assert (= a (lookup 'b (caddr old))))
                              (assert (not (memv (* a a) seen)))
                              (set! seen (cons (* a a) seen))))]
       [slow (parameterize ([on-live-switch record]) (live-batch coupled-walk inputs 'switch))]
       [fast (live-batch coupled-walk inputs 'adaptive)])
  (assert (= 384 (length seen) (live-result-switches slow)))
  (assert (= 2 (live-result-switches fast)))
  (assert (= 382 (live-result-inferred fast)))
  (for-each (lambda (r) (assert (equal? answers (live-result-value r))))
            (list slow fast (live-batch coupled-walk inputs 'plain))))

;; Deoptimization replays only the pure subtree. A fallback that happens
;; to return an exact result still cannot witness the suffix type guard.
(for-each
  (lambda (x)
    (let ([r (compare-run coupled-walk (list 1 2 1 2 x 2))])
      (assert (= 4 (live-result-fallbacks r)))
      (assert (= 0 (live-result-inferred r)))
      (assert (equal? (live-result-reports dynamic-run) (live-result-reports r)))))
  '(1.5 3/2))
(define traced-site (prepare-live coupled-walk))
(define (traced-start xs)
  (start-core
    (list 'app
          (list 'app (core '(lambda (token) (lambda (value) (trace (+ token value))))) (core '(trace 7)))
          (list 'app (live-site-program traced-site) (list 'quote xs))) '()))
(let* ([s (traced-start '(1 2 1 2 1.5 2))] [ref (record-run s morning)]
       [r (live-execute traced-site s 'adaptive morning 16)])
  (assert (= 4 (live-result-fallbacks r)))
  (assert (equal? ref (list (live-result-value r) (live-result-tape r))))
  (assert (= 2 (length (live-result-tape r)))))
;; Between two queries, an effect invalidates samples even if their
;; suffix is shared. The proof remains valid.
(let* ([a (coupled-input 1 (list 2 3 1 1))]
       [driver (core '(lambda (q) (lambda (xs) (+ (trace (q xs)) (q xs)))))]
       [s (start-core (list 'app (list 'app driver (live-site-program traced-site)) (list 'quote a)) '())]
       [r (live-execute traced-site s 'adaptive morning 16)])
  (assert (= 4 (live-result-switches r) (live-result-inferred r)))
  (assert (equal? (record-run s morning) (list (live-result-value r) (live-result-tape r)))))

;; The third projection compiles the learned linear functional. Check
;; a multivariate polynomial, including a rational coefficient and a
;; projection other than the first tuple entry, against the interpreter.
(let* ([terms (live-answer-terms '(v0 v1 v2)
                 (p+ (pconst -2) (pscale 3/2 (p* (pvar 'v2) (pvar 'v1)))))]
       [compiled (live-answer-compiler terms)])
  (assert (equal? compiled (mix live-answer-language terms)))
  (for-each
    (lambda (point)
      (let ([actual (guest-result (guest-call (unary-program compiled) point))])
        (assert (= actual (- (* 3/2 (caddr point) (cadr point)) 2)
                   ((eval (two-input live-answer-language)) terms point)))))
    '((0 3 1) (9 0 4) (2 -2 1/3))))
(let* ([r (live-run coupled-walk '(1 2 1 1 1 1) 'adaptive)]
       [f (live-result-residual r)])
  (assert (= 1152 (live-result-value r)))
  (assert (= 2 (live-result-switches r) (live-result-inferred r)))
  (assert (not (live-result-residual switch-run)))
  (for-each (lambda (a)
              (assert (= (+ 64 (* 16 a a)) (guest-result (guest-call f (list a a))))))
            '(-7 0 2 4 6 1/3 100))
  ;; A diagnostic residual assumes the same version, suffix and guard.
  (checkpoint "out/runtime-answer.img" (advance (start f))))

;; Save inside the first generated loop. There are still siblings on
;; the original continuation. The fresh process has no adaptive driver.
(define saved? #f)
(define (save-switch old next)
  (assert (eq? (cadddr old) (cadddr next)))
  (assert (pair? (cadddr next)))
  (unless saved?
    (let ([mid (advance next 200)])
      (assert (not (stopped? mid)))
      (checkpoint "out/runtime.img" mid)
      (set! saved? #t))))
(let* ([s (traced-start (coupled-input 1 (make-list 8 1)))]
       [r (parameterize ([on-live-switch save-switch])
            (live-execute traced-site s 'adaptive morning 16))])
  (assert saved?)
  (assert (= 22535 (live-result-value r)))
  (assert (equal? (live-result-tape r) '((trace 7 7) (trace 22535 22535)))))
(printf "Runtime checks passed, including ~a exhaustive inputs and 384 distinct call states.~%" trials)
