;; Original analyzer with the transfer already compiled by the lab's
;; self-generated compiler. Charge neither contender for this control.
(define (compiled-step m)
  (unary-program (auto-compile-transfer (cons 'dispatch (cdr (check-machine m))))))
(define (base-analysis m b seed budget)
  (unless (in-mask? seed (atoms m)) (error 'base-analysis "invalid seed"))
  (bounded-run (guest-call (list ai-block (compiled-step m)) (check-block m b) seed) budget))

(define (improve m b budget)
  (let ([src (residual-analysis ai-block (check-machine m) b)])
    (infer-loop src (atoms m) budget)))

(define (charge-setup a work)
  (make-attempt (attempt-status a) (attempt-value a) (+ work (attempt-work a))))
(define (run-improved p seed limit)
  (unless (in-mask? seed (loop-proof-width p)) (error 'run-improved "invalid seed"))
  (bounded-run (guest-call (optimized-analyzer p) seed) limit))
(define (cold-analysis m b seed limit)
  (let ([p (improve m b limit)])
    (if p
        (charge-setup (run-improved p seed (- limit (loop-proof-work p))) (loop-proof-work p))
        (make-attempt 'limit #f limit))))

;; Analyze the analyzer. Which of its internal fact bits can influence
;; the requested output bits? Run ai-block on the transposed dependencies
;; of its own residual, optimizing this second invocation by the same pass.
(define-record-type slice-proof (fields forward backward live restricted result work))
(define (slice-analysis m b seed goal limit)
  (unless (and (in-mask? seed (atoms m)) (in-mask? goal (atoms m)))
    (error 'slice-analysis "input outside machine"))
  (let ([left limit])
    (define (take! cost) (set! left (- left cost)))
    (define (build m b)
      (let ([p (improve m b left)])
        (when p (take! (loop-proof-work p))) p))
    (let* ([p (build m b)]
           [rows (and p (loop-proof-rows p))]
           [back (and p (build (dependency-machine rows) dependency-query))]
           [r (and back (run-improved back goal left))])
      (and r (eq? (attempt-status r) 'done)
           (let* ([live (attempt-value r)] [start (bitwise-and live seed)]
                  [restricted (map (lambda (row) (bitwise-and row live)) rows)])
             (take! (attempt-work r))
             (let ([f (bounded-run (guest-call (worklist-source restricted) start start) left)])
               (and (eq? (attempt-status f) 'done)
                    (make-slice-proof p back live restricted (attempt-value f)
                                      (+ (- limit left) (attempt-work f))))))))))

;; For every discarded source, no edge enters the live set. For all
;; subsets S this implies project(F(S)) = project(F(project(S))).
(define (verified-slice? proof seed goal)
  (guard (e [else #f])
    (let* ([p (slice-proof-forward proof)] [back (slice-proof-backward proof)]
           [rows (loop-proof-rows p)] [rev (loop-proof-rows back)]
           [keep (slice-proof-live proof)] [r (slice-proof-restricted proof)])
      (and (check-loop-proof p) (check-loop-proof back)
           (in-mask? seed (length rows)) (equal? rev (transpose-dependencies rows))
           (check-closure rev goal keep)
           (for-all (lambda (row new i)
                      (and (= new (bitwise-and keep row))
                           (or (bitwise-bit-set? keep i) (zero? new))))
                    rows r (iota (length rows)))
           (check-closure r (bitwise-and seed keep) (slice-proof-result proof))))))
