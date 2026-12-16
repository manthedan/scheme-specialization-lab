(load "regex-lab.ss")

;; Every column is a full call on the same CEK machine. Meter only step
;; transitions. Parsing, specialization, verification and list conversion
;; happen outside the guest matching counts.
(define (rx-costs p xs)
  (define (measure-call f . args)
    (let ([r (measure (apply guest-call f args) morning '=)])
      (assert (eq? #f (car r)))
      (cadr r)))
  (let ([q (regex-plan-fold p)])
    (list (measure-call regex-interpreter xs (regex-plan-start p))
          (measure-call (summary-original-source q) xs)
          (measure-call (plan-program q) xs)
          (measure-call (plan-program (regex-plan-finite p)) xs)
          (measure-call (regex-program p) xs))))

(define (show pattern mode sizes)
  (let* ([start (current-time 'time-monotonic)] [p (compile-regex pattern mode)]
         [dt (time-difference (current-time 'time-monotonic) start)]
         [staged (regex-plan-staged p)] [f (regex-plan-forward p)])
    (printf "~%~a ~s    ~d static entries -> ~d slots -> ~d suffix states -> ~d stream states~%"
            mode pattern (length (resumptions-entries staged))
            (length (summary-basis (regex-plan-fold p))) (finite-state-count (regex-plan-finite p))
            (vector-length (forward-masks f)))
    (printf "Compile and check ~,3f ms including ~d guest steps to specialize the entries~%"
            (+ (* 1000 (time-second dt)) (/ (time-nanosecond dt) 1000000)) (resumptions-steps staged))
    (printf "    n    interpreter       Mix only    discovered        finite        stream~%")
    (for-each
      (lambda (n)
        (apply printf "~5d ~14d ~14d ~13d ~13d ~13d~%" n
               (rx-costs p (make-list n (char->integer #\a))))) sizes)
    (flush-output-port)
    p))

(printf "Rejecting inputs of n copies of a. Counts are guest machine transitions.~%")
(define control (show "a*b" 'full '(32 64 128)))
(define twice (show "a*a*b" 'full '(32 64 128)))
(define thrice (show "a*a*a*b" 'full '(8 16 32)))
(define choices (show "(a|aa)*b" 'full '(8 12 16 20)))
(define nested (show "(a*)*b" 'full '(8 10 12)))
(define search-case (show "a*b" 'search '(32 64 128)))
(for-each
  (lambda (p)
    (assert (equal? (regex-program p) (regex-program control)))
    (assert (equal? (regex-scheme p) (regex-scheme control))))
  (list twice thrice choices nested))
(printf "~%All five full-match patterns generated identical guest and Chez programs.~%")
(printf "Here is the entire Chez matcher for (a|aa)*b.~%")
(pretty-print (regex-scheme choices))
(call-with-output-file "out/regex.scm"
  (lambda (port) (pretty-print `(define accepts? ,(regex-scheme choices)) port)) 'replace)
;; Capture a scanner after a prefix. Only the guest code and state cross
;; the process boundary. It can answer many future suffixes independently.
(define stream (regex-plan-forward choices))
(define state-after-prefix (regex-feed choices (regex-initial choices) "aaaa"))
(checkpoint "out/regex.img"
  (advance (start (forward-program stream state-after-prefix))))

;; A different growth axis. Vary the pattern, keeping the text unknown.
(define delay (compile-regex (string-append ".*a" (make-string 31 #\.))))
(define register (regex-plan-forward delay))
(assert (and (bit-forward? register) (= 32 (vector-length (bit-forward-rows register)))))
(printf "~%Is the 32nd character from the end an a?~%")
(printf "~a suffix classes -> ~a bits. No table of ~a prefix states was built.~%"
        (finite-state-count (regex-plan-finite delay)) (vector-length (bit-forward-rows register))
        (expt 2 32))
(pretty-print (forward-step-source register))
(pretty-print (forward-read-source register))
(call-with-output-file "out/regex-lookback.scm"
  (lambda (port) (pretty-print `(define lookback? ,(regex-scheme delay)) port)) 'replace)
