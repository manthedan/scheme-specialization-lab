;; A separate process reads the saved proof and guest program. The
;; compiler process has neither these test inputs nor the scorecard.
(load "windows/isolated.ss")
(define (morning op x) (error 'world "unexpected request" op x))
(load "challenges/manifest.ss")
(load "challenges/common.ss")
(load "challenges/inputs.ss")
(load "challenges/oracle.ss")
(load "challenges/tiers/corpus.ss")
(load "challenges/tiers/report.ss")
(define (rows-in file)
  (call-with-input-file file
    (lambda (port)
      (let loop ([rs '()])
        (let ([r (read port)]) (if (eof-object? r) (reverse rs) (loop (cons r rs))))))))
(define plans (rows-in "out/windows/plans.scm"))
(define examples (read-one "windows/examples.scm"))
(define sources (append (map task-source all-tasks) examples))
(define n-tasks (length all-tasks))
(define active (filter (lambda (p) (< (car p) n-tasks)) plans))
(define (task e) (list-ref all-tasks (car e)))
(define (entry i) (cadr (assv (+ n-tasks i) plans)))
(define (proof p) (vector-ref p 2))
(define (spec p) (win-field (proof p) 'source))
(define (code p) (vector-ref p 3))
(define (original p) (struct-original (vector-ref p 1)))
(define (layouts p)
  (if (eq? (car (spec p)) 'rolling) '() (win-field (proof p) 'layouts)))
(define (alternatives p)
  (map (lambda (layout) (window-memory-code (spec p) (proof p) layout)) (layouts p)))
(define (variants p)
  (if (eq? (vector-ref p 0) 'ordered-region) (alternatives p)
      (cons (code p) (alternatives p))))
(assert (= 220 n-tasks))
(assert (equal? (map (lambda (e) (task-name (task e))) active)
                '(shortest-signed sliding-max shortest-cover max-window-sum)))
(assert (= (length plans) (+ (length active) (length examples))))
(for-each (lambda (e)
            (assert (equal? (cadr e) (window-plan (list-ref sources (car e)))))
            (assert (member (code (cadr e)) (variants (cadr e))))) plans)

;; Check every certified address expression on translated intervals,
;; including the zero-length store. Sets are compared extensionally.
(for-each
  (lambda (effect)
    (assert (= 2 (length (addr-actions effect))))
    (for-each
      (lambda (op)
        (for-each
          (lambda (l)
            (for-each
              (lambda (n)
                (let* ([u (+ l n)] [p (+ (if (eq? 'l (cadr op)) l u) (caddr op))]
                       [before (map (lambda (x) (+ l x)) (iota n))]
                       [after (map (lambda (x) (+ l (list-ref op 3) x)) (iota (+ n effect)))])
                  (case effect
                    [(0) (assert (memv p before)) (assert (equal? before after))]
                    [(1) (assert (equal? (list-sort < (cons p before)) after))]
                    [(-1) (assert (equal? (remv p before) after))])))
              (if (= effect 1) '(0 1 2 5 37) '(1 2 5 37)))) '(-23 0 7)))
      (addr-actions effect))) '(-1 0 1))
(define (ablate p restriction)
  (let* ([s (spec p)]
         [facts (if (eq? (car s) 'range)
                    (addr-solve (caddr s) '(< z arg) restriction)
                    (addr-solve #f (cadddr s) restriction))])
    (length (win-field facts 'layouts))))
(for-each
  (lambda (p)
    (assert (= 2 (length (layouts p))))
    (for-each (lambda (mode) (assert (zero? (ablate p mode))))
              '(single-probe forget-time forget-score)))
  (list (entry 0) (entry 1) (entry 2)))
;; Positive control. In a prefix search the first hit depends on score.
;; The index is still needed for distance but need not be ordered.
(for-each
  (lambda (p)
    (assert (= 2 (ablate p 'forget-time)))
    (assert (zero? (ablate p 'forget-score)))
    (assert (zero? (ablate p 'single-probe))))
  (map cadr (filter (lambda (e) (eq? (car (spec (cadr e))) 'hit)) active)))

(define inputs
  (append (tiny-words '(-2 0 3/2 7) 4)
          '((7 7 7 0 7) (-2 1 6 0 1 7) (100 -500 102 -7 3) (4 -1 4 -1 4 -1)
            (2 2 2 2 2 2 2 2) (0 0 0 0 0 0 0) (9876543210 -5/2 -7 1 15))
          (list (iota 40) (reverse (iota 40))
                (map (lambda (i) (- (modulo (* i 31) 19) 9)) (iota 73)))))
(define comparisons 0)
(define runs 0)
(define (direct xs width op)
  (if (or (< width 1) (< (length xs) width)) '()
      (cons (apply op (list-head xs width)) (direct (cdr xs) width op))))
(define (check-program p)
  (let ([defs (vector-ref p 1)] [orig (original p)] [programs (variants p)] [desc (spec p)])
    (define (check args)
      (let ([want (reference-eval defs #f args)])
        (assert (equal? want (guest-result (apply guest-call orig args))))
        (when (eq? (car desc) 'range)
          (let* ([xs (car args)] [width (case (cadr desc)
                                         [(half-plus-one) (add1 (quotient (length xs) 2))]
                                         [(parameter) (cadr args)] [else (cadr desc)])]
                 [op (if (= 1 (rel-run (caddr desc) 1 2)) min max)])
            (assert (equal? want (direct xs width op)))))
        (for-each
          (lambda (program)
            (let ([got (guest-result (apply guest-call program args))])
              (unless (equal? got want) (error 'windows "incorrect output" desc args want got))
              (set! runs (add1 runs)))) programs)
        (set! comparisons (add1 comparisons))))
    (for-each
      (lambda (xs)
        (if (eq? (cadr desc) 'parameter)
            (for-each (lambda (k) (check (list xs k)))
                      (map sub1 (iota (+ (length xs) 3))))
            (check (list xs)))) inputs)))
(for-each (lambda (e) (check-program (cadr e))) plans)

;; Vary the threshold direction and strictness, the origin, stride of
;; the accumulated value, and the distance offset.
(define (seek-source test stride)
  `(begin
     (define (walk xs a d)
       (if (null? xs) 999 (let ((v (+ a (* 2 (car xs)))))
                            (if ,test d (walk (cdr xs) v (+ d ,stride))))))
     (define (score xs)
       (if (null? xs) 999 (min (walk xs 1/2 -1) (score (cdr xs)))))))
(for-each (lambda (test) (check-program (window-plan (seek-source test 1))))
          '((< v 1/2) (<= v -2) (> v 0) (>= v 1/2)))
(define (rewrite x from to)
  (cond [(equal? x from) to] [(pair? x) (cons (rewrite (car x) from to) (rewrite (cdr x) from to))]
        [else x]))
(define bad
  (list (seek-source '(= v 0) 1) (seek-source '(>= v 1) 2)
        (rewrite (car examples) 'max '+)
        (rewrite (car examples) '(- n 1) '(- n 2))
        (rewrite (car examples) '(scan (cdr xs) k) '(scan (cdr xs) (+ k 1)))
        (rewrite (caddr examples) '(+ 1 (- (length xs) k)) '(- (length xs) k))
        (rewrite (task-source (task (cadr active))) '(cadr xs) '(car xs))))
(for-each (lambda (src)
            (when (derive-try (lambda () (window-plan src)))
              (error 'windows "unsound acceptance" src))) bad)
(printf "~d source/input checks, ~d generated executions, ~d rejections.~%" comparisons runs (length bad))
