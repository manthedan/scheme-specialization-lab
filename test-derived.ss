(load "experiments.ss")
(load "challenges/manifest.ss")
(load "challenges/common.ss")
(load "challenges/inputs.ss")
(load "challenges/oracle.ss")
(load "challenges/tiers/corpus.ss")

(define trials 0)
(define checks 0)
(define unary-inputs
  (map list (append (tiny-words '(-2 0 1/2 3) 4)
                    '((0 4294967296 0 -4294967296) (2 2 2 2 2 2) (1 0 -1 0 1 1)))))
(define tree-inputs (exhaustive-samples 'tree))
(define grid-inputs (exhaustive-samples 'grid))
(define record-inputs
  (cons '(((1/2 . 4) (0 . -3) (1/2 . 2) (3 . 2)) (0 1/2 1/3 4 -1))
        (exhaustive-samples 'records)))
(define (exercise tag src profile inputs)
  (define p (discover-derived src))
  (define code (plan-program p))
  (define reference (original-challenge src profile))
  (assert (eq? (vector-ref p 0) tag))
  (assert (portable? p))
  (assert (null? (free (core code))))
  (assert (verified-derived? p))
  (for-each
    (lambda (i)
      (let ([bad (vector-copy p)])
        (vector-set! bad i #f)
        (assert (not (verified-derived? bad)))
        (assert (guard (e [else #t]) (plan-program bad) #f))))
    '(2 3))
  (for-each
    (lambda (args)
      (let ([expected (reference-eval (vector-ref p 1) (query-batch? profile) args)]
            [original (guest-result (apply guest-call reference args))]
            [actual (guest-result (apply guest-call code args))])
        (unless (and (equal? original expected) (equal? actual expected))
          (error 'derived "incorrect transformed answer" src args original expected actual))
        (set! checks (add1 checks))))
    inputs)
  (set! trials (add1 trials)))
(define (unary tag src) (exercise tag src 'numbers unary-inputs))
(define (reject src)
  (when (derive-try (lambda () (discover-derived src)))
    (error 'derived "accepted unsupported source" src)))

;; Beyond the benchmark. Compose a changing slope, an offset AND a
;; two-element suffix. Order matters for all three.
(unary 'list-builder
  '(begin
     (define (transform ys a b)
       (if (null? ys) (cons b (cons a ys))
           (cons (+ (* a (car ys)) b) (transform (cdr ys) a b))))
     (define (series vs)
       (if (null? vs) vs
           (if (negative? (car vs)) (cons (car vs) (series (cdr vs)))
               (transform (series (cdr vs)) (car vs) (- 1 (car vs))))))))
(reject '(begin
           (define (square xs) (if (null? xs) xs (cons (* (car xs) (car xs)) (square (cdr xs)))))
           (define (f xs) (if (null? xs) xs (square (f (cdr xs)))))))
(reject '(begin
           (define (g ys k) (if (null? ys) ys (cons (car ys) (g (cdr ys) (+ k 1)))))
           (define (f xs) (if (null? xs) xs (g (f (cdr xs)) 1)))))

(exercise 'tree-modes
  '(begin
     (define (paint t flag)
       (if (number? t) (if flag (* 3 t) (- 2 t))
           (+ (paint (car t) (not flag)) (paint (cdr t) flag))))
     (define (value t) (- (paint t #t) (paint t #f))))
  'tree tree-inputs)
(exercise 'grid-modes
  '(begin
     (define (toll a b last)
       (cond ((null? a) (+ last (length b))) ((null? b) (* last (length a)))
             (else (min (+ last (toll (cdr a) b 2))
                        (+ (car b) (toll a (cdr b) 1))))))
     (define (answer a b) (toll a b 3)))
  'grid grid-inputs)
(reject '(begin
           (define (walk t n) (if (number? t) n (walk (car t) (+ n 1))))
           (define (run t) (walk t 0))))
(reject '(begin
           (define (walk a b n) (if (null? a) 0 (walk a b 1)))
           (define (run a b) (walk a b 0))))

;; Closed thresholds on exact rationals and negative weights.
(exercise 'indexed-view
  '(define (mass xs k)
     (if (null? xs) 0
         (+ (mass (cdr xs) k)
            (if (<= (car (car xs)) k) (+ (* 3 k) (cdr (car xs))) 0))))
  'records record-inputs)
(exercise 'indexed-view
  '(define (count xs k)
     (if (null? xs) 0
         (+ (count (cdr xs) k)
            (if (and (= (car (car xs)) k) (pair? (cdr xs))) (cdr (cadr xs)) 0))))
  'records record-inputs)
(unary 'indexed-view
  '(begin
     (define (cost xs floor)
       (if (null? xs) 5
           (let ((pass (+ 3 (cost (cdr xs) floor))))
             (if (< (car xs) floor) pass (min pass (cost (cdr xs) (car xs)))))))
     (define (go xs) (cost xs -3))))
(unary 'indexed-view
  '(begin
     (define (mass xs k)
       (if (null? xs) 0 (+ (mass (cdr xs) k) (if (= (car xs) k) (* (car xs) 2) 0))))
     (define (tally xs ys)
       (if (null? xs) (length ys) (+ (mass ys (car xs)) (tally (cdr xs) ys))))
     (define (score xs) (tally xs xs))))
(reject '(begin
           (define (q xs k) (if (null? xs) 0 (+ (q (cdr xs) k) (if (< k (car xs)) (* k k) 0))))
           (define (f xs) (if (null? xs) 0 (+ (f (cdr xs)) (q (cdr xs) (car xs)))))))

;; Vary the start, the contribution, the comparison and both reducers.
(for-each
  (lambda (op)
    (unary 'endpoints
      `(begin
         (define (grow xs z d)
           (if (null? xs) 0
               (let ((next (+ z (- (* 2 (car xs)) 1))))
                 (,op (grow (cdr xs) next (+ d 1)) (if (= 2 next) d 0)))))
         (define (total xs) (if (null? xs) 0 (,op (total (cdr xs)) (grow xs -2 -1)))))))
  '(+ max))
(unary 'endpoints
  '(begin
     (define (inside xs z)
       (if (null? xs) 0 (let ((v (- z (car xs))))
                          (+ (inside (cdr xs) v) (if (and (<= -1 v) (<= v 1/2)) 1 0)))))
     (define (total xs) (if (null? xs) 0 (+ (total (cdr xs)) (inside xs 1))))))
(reject '(begin
           (define (run xs z d) (if (null? xs) 0 (+ (if (= z (car xs)) d 0)
                                                     (run (cdr xs) (- z (car xs)) (+ d 2)))))
           (define (sum xs) (if (null? xs) 0 (+ (sum (cdr xs)) (run xs 3 1))))))

;; Close blocks of equal running maxima, including ties and both signs
;; of the width coefficient. Clamping at a fractional bound is observable.
(for-each
  (lambda (op)
    (unary 'grouped-scan
      `(begin
         (define (extend xs h w)
           (if (null? xs) 0
               (let ((m (max (- (car xs) 1) h)))
                 (,op (extend (cdr xs) m (+ 1 w)) (+ (* m w) (* m m))))))
         (define (score xs)
           (if (null? xs) 0 (,op (score (cdr xs)) (extend xs -3/2 -2)))))))
  '(+ min max))
(reject '(begin
           (define (run xs h w)
             (if (null? xs) 0 (let ((m (min h (car xs))))
                                (+ (* m (* w w)) (run (cdr xs) m (+ w 1))))))
           (define (sum xs) (if (null? xs) 0 (+ (run xs (car xs) 0) (sum (cdr xs)))))))
(reject '(begin
           (define (run xs h)
             (if (null? xs) 0 (let ((m (min h (car xs)))) (+ m (run (cdr xs) m)))))
           (define (sum xs) (if (null? xs) 0 (+ (run xs (- 1 (car xs))) (sum (cdr xs)))))))

(unary 'checkpoints
  '(begin
     (define (seek xs k i)
       (if (null? xs) -4 (if (= (* 2 (car xs)) k) i (seek (cdr xs) k (- i 3)))))
     (define (amount xs)
       (if (null? xs) 0 (+ (seek (cdr xs) (car xs) 8) (amount (cdr xs)))))))
(unary 'checkpoints
  '(begin
     (define (seek xs k)
       (if (null? xs) xs (if (= k (car xs)) xs (seek (cdr xs) k))))
     (define (f xs)
       (if (null? xs) 0
           (let ((s (seek (cdr xs) (- 0 (car xs)))))
             (+ 1 (if (pair? s) (f (cdr s)) (f (cdr xs)))))))))
(reject '(begin
           (define (find xs k) (if (null? xs) xs (if (= k (car xs)) xs (find (cdr xs) k))))
           (define (f xs) (if (null? xs) 0 (f (cdr (find (cdr xs) (car xs))))))))

(unary 'support-strip
  '(begin
     (define (walk xs n)
       (cond ((< n 0) 0) ((null? xs) (if (= n 0) 7 0))
             (else (+ (walk (cdr xs) n)
                      (if (negative? (car xs)) (walk (cdr xs) (+ n 1)) (walk (cdr xs) (- n 1)))))))
     (define (go xs) (walk xs 2))))
;; Negative and fractional inputs must reach the original recurrence.
(unary 'support-box
  '(begin
     (define (p xs a b c)
       (if (null? xs) (if (and (= a 0) (= b 0) (= c 0)) 1 0)
           (+ (p (cdr xs) a b c) (p (cdr xs) (- a (car xs)) (- b 1) (- c 2)))))
     (define (run xs) (p xs 1 2 4))))
;; A fresh binding in dead fallback code used to break plan rechecking.
(reject '(begin
           (define (p xs a b)
             (if (null? xs) (if (and (= a 0) (= b 0)) 1 0)
                 (if #t (+ (p (cdr xs) a b) (p (cdr xs) (- a (car xs)) (- b 1)))
                     (length xs))))
           (define (run xs) (p xs 1 2))))
(reject '(begin
           (define (f xs n)
             (cond ((< n 0) 0) ((null? xs) (if (= n 0) 1 0))
                   (else (+ 1 (f (cdr xs) (- n 1))))))
           (define (go xs) (f xs 0))))
(printf "~d derived programs, ~d differential comparisons, altered plans rejected.~%" trials checks)

;; Delay every pop, pop immediately, and repeatedly merge ties. These
;; inputs have closed-form answers, even beyond the naive evaluator's
;; useful range. Check the default compiler as well as the work meter.
(define (stack-stress name)
  (define t (find (lambda (t) (eq? name (task-name t))) all-tasks))
  (define p (discover (task-source t)))
  (define code (plan-program p))
  (define (run shape n)
    (define flat? (eq? shape 'flat))
    (define xs (case shape
                 [(flat) (make-list n 7)]
                 [(up) (map add1 (iota n))]
                 [(down) (reverse (map add1 (iota n)))]))
    (define answer
      (case name
        [(slice-minima) (if flat? (/ (* 7 n (+ n 1)) 2) (/ (* n (+ n 1) (+ n 2)) 6))]
        [(histogram) (if flat? (* 7 n) (quotient (* (+ n 1) (+ n 1)) 4))]))
    (let ([r (challenge-work code (list xs))])
      (unless (= (car r) answer) (error 'stack-stress "wrong answer" name shape n r answer))
      (cadr r)))
  (assert (eq? (vector-ref p 0) 'grouped-scan))
  (for-each
    (lambda (shape)
      (let ([costs (map (lambda (n) (run shape n)) '(1024 2048 4096))])
        (printf "~a ~a at 1024, 2048, 4096: ~s~%" name shape costs)
        (assert (within-target? 'linear costs))))
    '(up down flat)))
(for-each stack-stress '(slice-minima histogram))

;; A solver running in isolation must emit exactly the plan selected
;; by normal discovery. Recheck both the proof and the code after I/O.
(call-with-input-file "reports/dominance/plans.scm"
  (lambda (in)
    (let loop ([n 0])
      (let ([entry (read in)])
        (if (eof-object? entry) (assert (= n 3))
            (let* ([src (task-source (list-ref all-tasks (car entry)))]
                   [p (cadr entry)] [changed (vector-copy p)])
              (assert (equal? p (discover src)))
              (assert (equal? (plan-program p) (vector-ref p 3)))
              (vector-set! changed 2 (cdr (vector-ref p 2)))
              (assert (not (verified-derived? changed)))
              (assert (guard (ex [else #t]) (plan-program changed) #f))
              (loop (add1 n))))))))
(display "Isolated plans match default discovery. Incomplete evidence rejected.\n")
