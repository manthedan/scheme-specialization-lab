(load "meta-lab.ss")
(load "lisp/research/reference.ss")
(load "lisp/regex/matcher.scm")
(define limit 1000000)
(define cases 0)
(define (declines? thunk) (guard (e [(discovery-miss? e) #t]) (thunk) #f))

;; Every relation on three points, with every starting set. Compare
;; with an independent worklist on lists of points. No clock or regex
;; assumptions occur in the optimizer or in this family.
(define (exercise m b)
  (let* ([p (improve m b limit)] [rows (loop-proof-rows p)]
         [old (list ai-block (compiled-step m))] [new (optimized-analyzer p)])
    (assert (check-loop-proof p))
    (for-each
      (lambda (seed)
        (let* ([expected (reference m seed b)] [g (discover-grouping rows (list seed))]
               [packed (pack-classes (grouping-classes g) seed)])
          (assert (check-closure rows seed expected))
          (assert (= expected (guest-result (guest-call old b seed))
                       (guest-result (guest-call new seed))
                       (guest-result (guest-call (grouped-program g) packed packed))))
          (set! cases (+ cases 1))))
      (masks (atoms m)))))
(do ([bits 0 (+ bits 1)]) ((= bits 512))
  (exercise (list 1 (cons 'go (map (lambda (i) (cons i (bitwise-bit-field bits (* 3 i) (+ (* 3 i) 3))))
                                  '(0 1 2)))) '((repeat (go)))))
(define sample '(5 (pick (0 . 3) (1 . 4) (2 . 0)) (swap (0 . 4) (1 . 2) (2 . 1))))
(define actions '((repeat ((either (pick) (swap))))))
(exercise sample actions)

;; A request can finish before the trigger, or return to a caller with
;; pending instructions. An unsupported loop continues interpreting.
(for-each (lambda (b)
            (for-each
              (lambda (seed)
                (for-each
                  (lambda (round)
                    (let* ([r (live-analysis sample b seed round limit)]
                           [a (car r)])
                      (assert (eq? 'done (attempt-status a)))
                      (assert (= (attempt-value a) (reference sample seed b)))))
                  '(0 1 2 9))) (masks 3)))
          (list actions '((repeat (pick)) swap) '(pick (repeat (swap)) pick)
                '((repeat (pick pick))) '((repeat ((repeat (swap)) pick))) '(pick swap)))
(let* ([observed #f]
       [r (parameterize ([on-meta-switch
                           (lambda (old new)
                             (assert (eq? (cadddr old) (cadddr new)))
                             (assert (pair? (cadddr new)))
                             (set! observed #t))])
            (live-analysis sample '((repeat (pick)) swap) 1 1 limit))])
  (assert observed)
  (assert (= (migration-known (cadr r)) 3))
  (assert (= (migration-pending (cadr r)) 2)))
(assert (not (cadr (live-analysis sample actions 0 1 limit))))
(assert (not (cadr (live-analysis sample '((repeat (pick pick))) 1 0 limit))))
(assert (declines? (lambda () (improve sample '((repeat (pick pick))) limit))))

;; Check both directions of the learned representation, including words
;; with no current observer. An omitted edge or a partial class must fail.
(let* ([problem (clock-problem 8 4)] [m (car problem)] [b (cadr problem)] [seed (caddr problem)]
       [p (improve m b limit)] [rows (loop-proof-rows p)] [g (discover-grouping rows (list seed))]
       [classes (grouping-classes g)] [bad-rows (cons 0 (cdr (grouping-rows g)))])
  (assert (= 9 (length classes)))
  (assert (verified-grouping? rows (list seed) g))
  (assert (not (verified-grouping? rows (list 1) g)))
  (assert (not (verified-grouping? rows (list seed) (make-grouping classes bad-rows))))
  (assert (not (check-loop-proof
                 (make-loop-proof (loop-proof-source p) (atoms m) (cons 0 (cdr rows)) 0))))
  (assert (not (check-closure rows seed seed)))
  (assert (not (check-closure rows seed (- (singleton (atoms m)) 1)))))

;; The analyzer's own backward slice is exact for every goal and seed.
(for-each
  (lambda (seed)
    (for-each
      (lambda (goal)
        (let* ([s (slice-analysis sample actions seed goal limit)]
               [expected (reference sample seed actions)])
          (assert (verified-slice? s seed goal))
          (assert (= (bitwise-and goal expected) (bitwise-and goal (slice-proof-result s))))
          (assert (not (verified-slice? (make-slice-proof
                                         (slice-proof-forward s) (slice-proof-backward s)
                                         (slice-proof-live s) (slice-proof-restricted s)
                                         (bitwise-xor 1 (slice-proof-result s)) 0) seed goal)))))
      (masks 3))) (masks 3))

;; Cap includes the guest optimizer. Do not release a partial result.
(let* ([a (cold-analysis sample actions 1 limit)] [exact (attempt-work a)])
  (assert (equal? 'done (attempt-status (cold-analysis sample actions 1 exact))))
  (for-each (lambda (budget)
              (let ([r (cold-analysis sample actions 1 budget)])
                (assert (eq? 'limit (attempt-status r)))
                (assert (not (attempt-value r)))
                (assert (= budget (attempt-work r)))))
            (list 0 1 (- exact 1))))
(assert (not (slice-analysis sample actions 1 1 100)))
(assert (eq? 'limit (attempt-status (car (live-analysis sample actions 1 0 400)))))

;; Propose altered analyzers. Operators other than the supported joins,
;; an inverted stop condition or an effect must never pass as the same loop.
(define (rewrite tree old new)
  (cond [(equal? tree old) new] [(pair? tree) (map (lambda (x) (rewrite x old new)) tree)]
        [else tree]))
(define plain (residual-analysis ai-block sample actions))
(for-each (lambda (bad) (assert (declines? (lambda () (infer-loop bad 3)))))
          (list (rewrite plain 'bits-or 'bits-and) (rewrite plain '= '<)
                (rewrite plain 'bit-member? 'trace) '(let () x) 'x))
(let* ([renamed (rewrite (rewrite ai-block 'known 'bits) 'close 'iterate)]
       [p (infer-loop (residual-analysis renamed sample actions) 3)])
  (assert (equal? (loop-proof-rows p) (loop-proof-rows (infer-loop plain 3)))))

;; The regex reader has no staging hints. A second example places the
;; static configuration last. Refuse ambiguous or dynamic configurations.
(assert (= 0 (staged-reader-static-index regex-reader)))
(define second '(define (repeated rest table)
                 (if (null? table) (null? rest)
                     (if (null? rest) #t
                         (if (= (car table) (car rest))
                             (repeated (cdr rest) (cons (car table) (cdr table))) #f)))))
;; Reconstruct the same singleton configuration after each literal.
(define other (infer-reader second))
(assert (= 1 (staged-reader-static-index other)))
(let* ([s (specialize-resumptions (resumption-compiler (staged-reader-body other)) '(7))]
       [raw (discover (resumptions-source s))])
  (assert (verified-updates? raw))
  (assert (guest-result (guest-call (plan-program raw) '(7 7))))
  (assert (not (guest-result (guest-call (plan-program raw) '(7 8))))))
(assert (declines? (lambda () (infer-reader '(define (both l r) (if (null? l) #f (null? r)))))))
(assert (declines? (lambda () (infer-reader '(define (f a b) (f (cons (car b) a) (cdr b)))))))
(assert (equal? (auto-compile-transfer (cons 'dispatch (cdr sample)))
                (mix ai-language (cons 'dispatch (cdr sample)))))
(for-each
  (lambda (s)
    (let ([p (compile-regex s)])
      (for-each (lambda (x) (assert (eq? (recognize (regex-plan-start p) (regex-input x))
                                         (regex-match? p x))))
                '("" "a" "ab" "aaaab" "ba" "λa"))))
  '("a*a*b" "(a|aa)*b" "(a*)*b" "λ."))
;; Validate the extraction direction on non-palindromes, empty words,
;; different character partitions and a negative control.
(for-each
  (lambda (test)
    (let* ([e (common-language (car test) (cadr test))] [m (intersection-machine e)]
           [r (cold-analysis m (intersection-block e) (intersection-seed e) limit)]
           [mask (attempt-value r)] [w (common-witness e mask)])
      (assert (equal? (caddr test) w))
      (assert (eq? (not w) (disjoint-certificate? e mask)))
      (when w (assert (regex-interpret (car test) w)) (assert (regex-interpret (cadr test) w)))))
  '(("ab|xyz" "a." "ab") ("(a|b)*" "b*" "") ("λa" ".a" "λa") ("ab*" "ba*" #f)))
;; A shared label is a sufficient certificate only. Two languages
;; can be disjoint even when this equivalence merges accepting states.
(define (reader-of s) (regex-plan-finite (compile-regex s)))
;; No fixed parity domain. Discover the three phases plus a sink.
(let* ([a (reader-of "(aaa)*")] [b (reader-of "a(aaaaaa)*")]
       [p (separate-readers a b limit)])
  (assert (verified-separation? a b p))
  (assert (= 4 (bitwise-bit-count (separation-reached p)))))
(let* ([a (reader-of (multiple-of 14))]
       [b (reader-of (string-append "a" (multiple-of 16)))]
       [c (reader-of (string-append "aa" (multiple-of 16)))]
       [p (separate-readers a b limit)] [labels (separation-labels p)])
  (assert (verified-separation? a b p))
  (assert (not (separate-readers a c limit)))
  (assert (not (separate-readers a b 1)))
  (assert (not (verified-separation? a c p)))
  (assert (not (verified-separation? a b (make-separation labels 0 0))))
  (assert (not (verified-separation? a b (make-separation (map (lambda (_) 0) labels) 1 0))))
  (let ([bad (list-copy labels)])
    (set-car! (cddr bad) (modulo (+ 1 (caddr labels)) 3))
    (assert (not (verified-separation? a b (make-separation bad 7 0))))))
(let* ([a (reader-of "(a|b)*")] [b (reader-of "c")] [e (intersect-plans a b)]
       [r (cold-analysis (intersection-machine e) (intersection-block e) (intersection-seed e) limit)])
  (assert (not (separate-readers a b limit)))
  (assert (disjoint-certificate? e (attempt-value r))))
;; Cross-check the shortcut on independent alphabets, sinks, nullable
;; readers and distinguishing characters on either side of the surrogate gap.
(define readers (map reader-of '("" "." "a" "a*" "(aa)*" "a(aa)*" "a|b" "λa" "\xd7ff;" "\xe000;" "\x10ffff;")))
(for-each
  (lambda (a)
    (for-each
      (lambda (b)
        (let ([p (separate-readers a b limit)])
          (when p
            (let* ([e (intersect-plans a b)] [answer (reference (intersection-machine e)
                         (intersection-seed e) (intersection-block e))])
              (assert (verified-separation? a b p))
              (assert (disjoint-certificate? e answer)))))) readers)) readers)

(printf "Meta checks passed. ~d exhaustive relation/seed comparisons, migration, staging, budgets and false proofs.~%" cases)
