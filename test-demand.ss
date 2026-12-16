(load "experiments.ss")
(load "challenges/common.ss")
(load "challenges/inputs.ss")
(load "challenges/oracle.ss")

(define (check got want context)
  (unless (equal? got want) (error 'demand "disagreement" got want context)))
(define (words n)
  (if (zero? n) '(())
      (let ([tails (words (- n 1))])
        (cons '() (apply append (map (lambda (v) (map (lambda (t) (cons v t)) tails)) '(-1 2)))))))
(define inputs (words 3))
(define comparisons 0)
(define (exercise src expected)
  (let* ([p (discover-grid src)] [native (compile-grid p)] [code (plan-program p)]
         [defs (struct-definitions src 2)] [orig (struct-original defs)])
    (check (grid-schedule p) expected src)
    (check (verified-grid? p) #t src)
    (check (free (core code)) '() src)
    (for-each
      (lambda (xs)
        (for-each
          (lambda (ys)
            (let* ([args (list xs ys)] [v (reference-eval defs #f args)])
              (check (guest-result (guest-call orig xs ys)) v (cons src args))
              (check (guest-result (guest-call code xs ys)) v (cons src args))
              (check (native (list->vector xs) (list->vector ys)) v (cons src args))
              (set! comparisons (+ 1 comparisons))))
          inputs))
      inputs)
    p))

;; Same three potential offsets as edit distance. Only one can fire.
;; Both boundaries recurse, and the result needs a continuation.
(define merge-cost
  '(define (combine a b)
     (cond ((null? a) (if (null? b) 0 (+ 2 (combine a (cdr b)))))
           ((null? b) (+ 5 (combine (cdr a) b)))
           ((< (car a) (car b)) (+ 7 (combine (cdr a) b)))
           ((< (car b) (car a)) (+ 3 (combine a (cdr b))))
           (else (+ 11 (combine (cdr a) (cdr b)))))))
(define merge-plan (exercise merge-cost 'single-path))
(define edit-plan (exercise (read-one "examples/edit-distance.scm") 'rectangle))
(check (grid-demands merge-plan) '(0 1 1 1) 'merge)
(check (grid-demands edit-plan) '(0 0 0 3) 'edit)
(check (sort string<? (map (lambda (e) (format "~s" e)) (grid-dependencies edit-plan)))
       (sort string<? (map (lambda (e) (format "~s" e)) (grid-dependencies merge-plan)))
       'same-edges)
(check (length (grid-overlaps merge-plan)) 2 'potential-diamonds)

;; Vary the ordered pair of branch offsets and the observed lengths.
;; This includes both orientations, one moving axis, repeated offsets in
;; exclusive arms, arithmetic after the call and nonzero terminal values.
(define moves '((go (cdr l) r) (go l (cdr r)) (go (cdr l) (cdr r))))
(for-each
  (lambda (left)
    (for-each
      (lambda (right)
        (for-each
          (lambda (weight)
            (exercise
              `(define (go l r)
                 (cond ((null? l) 2) ((null? r) 7)
                       ((< (car l) (car r)) (+ ,weight ,left))
                       (else (- ,right ,weight))))
              (if (and (equal? left right) (equal? left (caddr moves))) 'diagonal 'single-path)))
          '(1 (length l) (length r) (- (length l) (length r)))))
      moves))
  moves)

;; The test itself may need a recursive answer. Counting only the arms
;; would turn a real search back into a recursive tree.
(define guard-search
  '(define (probe a b)
     (cond ((null? a) #t) ((null? b) #f)
           (else (or (probe (cdr a) b) (probe a (cdr b)))))))
(check (grid-demands (exercise guard-search 'rectangle)) '(0 0 0 2) 'short-circuit)
(exercise '(define (invert a b)
             (cond ((null? a) #t) ((null? b) #f)
                   (else (if (invert a (cdr b)) #f #t))))
          'single-path)
;; A decision on an axis matters even if the interior is harmless.
(exercise '(define (rim a b)
             (cond ((null? a) (if (null? b) 1 (+ (rim a (cdr b)) (rim a (cdr b)))))
                   ((null? b) 0) (else (rim (cdr a) b))))
          'rectangle)
;; A let-bound read may be duplicated by symbolic unfolding. Even equal
;; offsets must not be inlined twice. The diagonal backend already shares.
(exercise '(define (repeat a b)
             (if (null? b) 1 (let ((v (repeat a (cdr b)))) (+ v v))))
          'rectangle)
(exercise '(define (repeat a b)
             (if (or (null? a) (null? b)) 1
                 (+ (repeat (cdr a) (cdr b)) (repeat (cdr a) (cdr b)))))
          'diagonal)
(define bad (vector-copy merge-plan))
(vector-set! bad 2 (vector-ref edit-plan 2))
(check (verified-grid? bad) #f 'changed-equations)
(check (guard (ex [else 'refused]) (compile-grid bad) 'accepted) 'refused 'native)
(printf "~d input pairs checked against original, guest and native code.~%" comparisons)

;; An end-to-end control with the old rectangular lowering, using the
;; unmodified benchmark program. No task name reaches the compiler.
(define candidate (list-ref (assq 'is-subsequence (read-one "challenges/tiers/easy.scm")) 6))
(define plan (discover candidate))
(check (grid-schedule plan) 'single-path candidate)
(check (grid-demands plan) '(0 0 0 1) candidate)
(pretty-print (plan-report plan))
(define functions (list (structural-original plan) (grid-rectangular-program plan) (plan-program plan)))
(define (compare-work label args)
  (let* ([runs (map (lambda (f) (challenge-work f args)) functions)] [costs (map cadr runs)])
    (check (map car runs) (make-list 3 (caar runs)) args)
    (unless (<= (caddr costs) (car costs)) (error 'demand "excess work" label costs))
    (apply printf "~12a ~9d ~10d ~10d~%" label costs)))
(printf "n = 96        Original  Rectangle  Selected~%")
(compare-work 'disjoint (arena-args 'grid 96 0))
(compare-work 'mixed (arena-args 'grid 96 1))
(compare-work 'equal (list (iota 96) (iota 96)))
;; A tail path on this input visits 100,001 cells. A rectangle would
;; require over ten billion. Check native execution without a timer.
(check ((compile-grid plan) (make-vector 100000 1) (make-vector 100000 2)) #f 'long-path)
