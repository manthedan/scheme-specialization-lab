;; Search and measurement are separate invocations. Results here are
;; from execution of the reloaded plan, never timed host code.
(load "dominance/check.ss")
(define old (read-rows "challenges/tiers/before-dominance.scm"))
(define (checked-work code xs want)
  (let ([r (challenge-work code (list xs))])
    (unless (equal? (car r) want) (error 'run "incorrect result" (length xs) r want))
    (cadr r)))
(define (main-report out)
  (define (say fmt . args) (apply fprintf out fmt args))
  (define (cell x) (if x (format "~:d" x) "—"))
  (define (shared e)
    (let* ([task (task-of e)] [p (cadr e)] [row (assq (label e) old)]
           [n (task-n task)] [xs (car (tier-args task n 0))]
           [answer (reference-eval (vector-ref p 1) #f (list xs))]
           [naive (checked-work (struct-original (vector-ref p 1)) xs answer)]
           [work (lambda (c) (checked-work c xs answer))]
           [now (work (vector-ref p 3))]
           [unordered (and (group? p) (work (without-order p)))]
           [ages (and (group? p) (eq? 'earliest (field p 'summary)) (work (without-age p)))])
      (assert (= naive (list-ref row 7)))
      (say "| ~a | ~d | ~a | ~a | ~a | ~a | **~a** | ~,1f× |~%"
           (source-link row) n (cell naive) (cell (list-ref row 8)) (cell unordered)
           (cell ages) (cell now) (inexact (/ naive now)))))
  (define (sweep e)
    (let* ([p (cadr e)] [task (task-of e)] [defs (vector-ref p 1)] [ns '(32 64 128)]
           [inputs (map (lambda (n) (if (group? p) (map add1 (iota n)) (reverse (map add1 (iota n))))) ns)]
           [answers (map (lambda (xs) (reference-eval defs #f (list xs))) inputs)])
      (define (run code name)
        (let ([costs (map (lambda (xs y) (checked-work code xs y)) inputs answers)])
          (apply say "| ~a | ~a | ~a | ~a | ~a | ~,2f× |~%"
                 (label e) name (append (map cell costs) (list (inexact (/ (caddr costs) (cadr costs))))))
          costs))
      (when (group? p)
        (let ([slow (run (without-order p) "Unordered")])
          (assert (> (caddr slow) (* 3 (cadr slow))))))
      (assert (within-target? 'linear (run (vector-ref p 3) "Selected")))))
  (define (stress e)
    (let ([p (cadr e)])
      (for-each
        (lambda (shape)
          (define (run n)
            (let* ([xs (map add1 (iota n))]
                   [inputs (case shape [(increasing) xs] [(decreasing) (reverse xs)]
                                      [(constant) (make-list n 7)])]
                   [flat (eq? shape 'constant)]
                   [answer (case (label e)
                             [(slice-minima) (if flat (/ (* 7 n (+ n 1)) 2) (/ (* n (+ n 1) (+ n 2)) 6))]
                             [(histogram) (if flat (* 7 n) (quotient (* (+ n 1) (+ n 1)) 4))]
                             [(increasing-triplet) (eq? shape 'increasing)])])
              (checked-work (vector-ref p 3) inputs answer)))
          (let ([costs (map run '(1024 2048 4096))])
            (assert (within-target? 'linear costs))
            (apply say "| ~a | ~a | ~a | ~a | ~a |~%" (label e) shape (map cell costs))))
        '(increasing decreasing constant))))
  (say "# Can a compiler derive a monotone stack?~%~%")
  (say "[Method and limits](../../DOMINANCE.md) · [Serialized plans and generated Scheme](plans.scm) · [All 220 programs](../../challenges/tiers/SCORES.md)~%~%")
  (say "The isolated solver accepted **~d of ~d** Scheme programs. Two replace previously hand-coded schedules. One converts an earlier decline into a win. The full compiler runs other analyses as well.~%~%" (length plans) (length all-tasks))
  (say "## Shared inputs~%~%")
  (say "All columns count guest work units. **Previous** comes from the [183-win snapshot](../../challenges/tiers/before-dominance.scm). **Unordered** removes the order invariant. **Both ages** keeps both endpoints when the solver proved one would do. A dash means the comparison does not apply or no plan existed. Ratios divide original work by selected work.~%~%")
  (say "| Program | n | Original | Previous | Unordered | Both ages | Selected | Ratio |~%| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |~%")
  (for-each shared plans)
  (say "~%## What the search returned~%~%")
  (say "The search considers ~d list expressions per branch per layout. These are the actual selected instructions for each layout. Comparisons are between the existing head key and the incoming key. Both slice programs produced identical instructions.~%~%" (length layout-language))
  (let* ([p (cadar plans)] [options (field p 'layouts)])
    (assert (equal? options (field (cadr (cadr plans)) 'layouts)))
    (say "| Allowed earlier vs later keys | Bound | Head smaller | Equal | Head larger |~%| --- | --- | --- | --- | --- |~%")
    (for-each (lambda (s)
                (apply say "| `~s` | ~a | `~s` | `~s` | `~s` |~%"
                       (car s) (cadr s) (map (lambda (cmp) (cdr (assq cmp (caddr s)))) rel-cases)))
              options))
  (say "~%In the linear row, `(cons new rows)` returns the entire old list under one new record. `(recur both)` merges the head into the pending group and processes the tail. Each recursive step permanently removes one record. Equality can merge and immediately return.~%~%")
  (say "| Program | Observation kept | Order or simulation relation |~%| --- | --- | --- |~%")
  (for-each (lambda (e)
              (let ([p (cadr e)])
                (say "| ~a | ~a | `~s` |~%" (label e) (field p (if (group? p) 'summary 'merge))
                     (field p (if (group? p) 'selected 'simulates))))) plans)
  (say "~%## Does the order proof matter?~%~%")
  (say "Increasing inputs keep many different minima alive. Decreasing inputs force the triplet search to exhaust the input. We checked answers with the independent memoized evaluator.~%~%")
  (say "| Program | Schedule | n = 32 | 64 | 128 | Last doubling |~%| --- | --- | ---: | ---: | ---: | ---: |~%")
  (for-each sweep plans)
  (say "~%## Larger inputs~%~%")
  (say "These answers use closed forms. On increasing input the triplet scan stops after three values. Reversed and constant inputs expose the full scan cost.~%~%")
  (say "| Program | Input | n = 1,024 | 2,048 | 4,096 |~%| --- | --- | ---: | ---: | ---: |~%")
  (for-each stress plans)
  (say "~%## Independent checks~%~%")
  (say "The three benchmark programs and ~d additional variants ran on ~:d inputs each. We checked ~:d source/input pairs against the original guest and a separate interpreter, then checked **~:d generated executions** including alternative layouts. All ~d unsupported variations were declined.~%~%" (length variants) (length cases) checked runs (length rejections))
  (say "| Additional program | Inferred layout or merge | Summary or simulation |~%| --- | --- | --- |~%")
  (for-each (lambda (v)
              (let ([p (isolated-plan (cadddr v))])
                (say "| ~a | `~s` | `~s` |~%" (car v) (field p (if (group? p) 'selected 'merge))
                     (field p (if (group? p) 'summary 'simulates))))) variants)
  (say "~%Run `make dominance-test` to repeat the search in a clean process, execute the emitted code and compare this report and the saved plans byte for byte. Work excludes search, compilation, elapsed time and integer bit costs.~%"))
(call-with-output-file "out/dominance/REPORT.md" main-report 'replace)
