(load "meta-lab.ss")
(define cap 1000000)
(define (elapsed start)
  (let ([dt (time-difference (current-time 'time-monotonic) start)])
    (+ (* 1000 (time-second dt)) (/ (time-nanosecond dt) 1000000))))
(define (save-source file value)
  (call-with-output-file file (lambda (out) (pretty-print value out)) 'replace))

;; Build each closure once, including setup in both elapsed times.
;; Vary the input so caching a previous answer cannot help.
(define (compare-batch m b)
  (define seeds (map singleton (iota 12)))
  (define (batch f)
    (map (lambda (s) (attempt-value (bounded-run (apply-value f s '()) (greatest-fixnum)))) seeds))
  (let* ([t0 (current-time 'time-monotonic)]
         [old (batch (guest-result (guest-call (list ai-block (compiled-step m)) b)))]
         [baseline (elapsed t0)] [t1 (current-time 'time-monotonic)]
         [new (batch (guest-result (start (optimized-analyzer (improve m b cap)))))]
         [optimized (elapsed t1)])
    (assert (equal? old new))
    (printf "12 distinct seeds, including setup once per batch (ms). Original ~,2f, improved ~,2f.~%"
            baseline optimized)))

(printf "Self-optimization of the guest abstract interpreter. Limit ~d guest work units.~%" cap)
(printf "Regex static parameter inferred as ~s. No staging annotations in the matcher.~%"
        (list-ref (cdadr regex-source) (staged-reader-static-index regex-reader)))
;; This control retains only the set of states reachable in each reader
;; separately. Witnesses on the two sides need not be the same string.
(define (individually-accepts? p)
  (let* ([m (forward-relation p)]
         [rows (apply map (lambda edges (cons (caar edges) (apply bitwise-ior (map cdr edges))))
                      (map cdr (cdr m)))]
         [one (list (car m) (cons 'read rows))]
         [r (base-analysis one arbitrary-input (singleton (car (summary-empty p))) (greatest-fixnum))])
    (possible? (car m) (attempt-value r))))

;; Discover the relation before asking for any product. The learner
;; gets the two finite tables and the initial cursor of each reader.
(define (try-separation n m)
  (let* ([left (regex-plan-finite (compile-regex (multiple-of n)))]
         [right (regex-plan-finite (compile-regex (string-append "a" (multiple-of m))))]
         [t (current-time 'time-monotonic)]
         [p (separate-readers left right cap)] [ms (elapsed t)]
         [labels (separation-labels p)] [k (+ 1 (apply max labels))])
    (assert (and (individually-accepts? left) (individually-accepts? right)))
    (assert (verified-separation? left right p))
    (assert (= 3 k))
    (printf "~%Separate analyses both allow acceptance. Learned ~d shared classes from ~d + ~d states.~%"
            k (finite-state-count left) (finite-state-count right))
    (printf "Proved disjoint without constructing ~d pairs. Guest work ~d, incl. host ~,2f ms.~%"
            (* (finite-state-count left) (finite-state-count right)) (separation-work p) ms)
    (when (= n 14) (save-source "out/shared-labels.scm" labels))))
(try-separation 14 16)
(try-separation 46 52)

(define (trial offset)
  (let* ([example (period-problem offset)]
         [m (intersection-machine example)] [b (intersection-block example)]
         [seed (intersection-seed example)] [goal (car m)]
         [old (base-analysis m b seed cap)]
         [t0 (current-time 'time-monotonic)]
         [proof (improve m b cap)] [setup (loop-proof-work proof)]
         [run (run-improved proof seed (- cap setup))] [answer (attempt-value run)]
         [cold (elapsed t0)]
         [t1 (current-time 'time-monotonic)]
         [uncapped (base-analysis m b seed (greatest-fixnum))] [baseline (elapsed t1)]
         [t2 (current-time 'time-monotonic)]
         [again (run-improved proof seed cap)] [warm (elapsed t2)]
         [slice (slice-analysis m b seed goal cap)])
    (assert (eq? 'limit (attempt-status old)))
    (assert (eq? 'done (attempt-status run)))
    (assert (= answer (attempt-value uncapped) (attempt-value again)))
    (assert (check-closure (loop-proof-rows proof) seed answer))
    (assert (verified-slice? slice seed goal))
    (assert (= (slice-proof-result slice) (bitwise-and answer (slice-proof-live slice))))
    (printf "~%Lengths 14i versus 16j + ~d. Product ~d states, ~d reachable.~%"
            offset (atoms m) (bitwise-bit-count answer))
    (printf "Original at cap: ~a. Uncapped: ~d. Improved: ~d + ~d = ~d.~%"
            (attempt-status old) (attempt-work uncapped) setup (attempt-work run) (+ setup (attempt-work run)))
    (printf "Elapsed ms incl. host work, one sample. Original ~,2f, cold ~,2f, reused ~,2f.~%"
            baseline cold warm)
    (printf "Two levels in one budget: ~d. Backward analysis kept ~d of ~d bits.~%"
            (slice-proof-work slice) (bitwise-bit-count (slice-proof-live slice)) (atoms m))
    ;; The second invocation must fit in what the first one left.
    ;; Give the original solver exactly the same dependencies and fuel.
    (let* ([deps (dependency-machine (loop-proof-rows proof))]
           [remaining (- cap setup)]
           [control (base-analysis deps dependency-query goal remaining)]
           [full (base-analysis deps dependency-query goal (greatest-fixnum))])
      (assert (eq? 'limit (attempt-status control)))
      (assert (= (attempt-value full) (slice-proof-live slice)))
      (printf "Original solver on its own dependencies needs ~d, with ~d left after inference.~%"
              (attempt-work full) remaining))
    (if (possible? goal answer)
        (let ([word (common-witness example answer)])
          (assert (= 98 (string-length word)))
          (assert (regex-interpret (multiple-of 14) word))
          (assert (regex-interpret (string-append "aa" (multiple-of 16)) word))
          (printf "Intersection. Shortest witness checked in both interpreters: ~d a's.~%" (string-length word)))
        (begin
          (assert (= 1 offset))
          (assert (disjoint-certificate? example answer))
          (printf "Disjoint. Checked the seed, closure under every character class and exclusion of every joint accepting state.~%")
          (compare-batch m b)
          (let ([staged (bounded-run (guest-call (original-analyzer proof) seed) (greatest-fixnum))])
            (assert (= answer (attempt-value staged)))
            (assert (> (attempt-work staged) cap))
            (printf "Specialization alone, before the worklist rewrite: ~d.~%" (attempt-work staged)))
          (save-source "out/analyzer-before.scm" (original-analyzer proof))
          (save-source "out/analyzer-after.scm" (optimized-analyzer proof))
          (save-source "out/invariant.scm" answer)))
    (flush-output-port)))
(trial 1)
(trial 2)

;; Catch the unmodified guest in mid-analysis. Save as soon as the new
;; code has been installed, with its surrounding continuation untouched.
(let* ([problem (clock-problem 64 2)] [m (car problem)] [b (cadr problem)] [seed (caddr problem)]
       [raw (base-analysis m b seed (greatest-fixnum))]
       [r (parameterize ([on-meta-switch
                           (lambda (old new)
                             (assert (eq? (cadddr old) (cadddr new)))
                             (checkpoint "out/meta.img" new))])
            (live-analysis m b seed 2 cap))]
       [a (car r)] [move (cadr r)] [g (migration-domain move)])
  (assert (= (attempt-value raw) (attempt-value a)))
  (assert (> (attempt-work raw) cap))
  (assert (not (possible? (car m) (attempt-value a))))
  (assert (possible? (cadddr problem) (attempt-value a)))
  (save-source "out/meta-answer.scm" (attempt-value a))
  (printf "~%Live switch after ~d rounds. ~d known bits, ~d still pending.~%"
          (migration-round move) (bitwise-bit-count (migration-known move))
          (bitwise-bit-count (migration-pending move)))
  (printf "Derived ~d exact groups for ~d bits. Original ~d, live ~d including guest inference.~%"
          (length (grouping-classes g)) (atoms m) (attempt-work raw) (attempt-work a)))
