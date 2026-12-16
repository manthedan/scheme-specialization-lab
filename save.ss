(load "experiments.ss")

;; There is no tape to replay for a pure reduction. Save the actual stack.
(define paused (advance (start (expression (check factorial))) 53))
(assert (not (stopped? paused)))
(checkpoint "out/factorial.img" paused)
(define fork (advance (start (expression (check weather)))))
(checkpoint "out/clock.img" fork)
(checkpoint "out/morning.img" (waiting 8))
(checkpoint "out/evening.img" (waiting 18))
(define tape (cadr (record-run fork morning)))
(call-with-output-file "out/morning.tape" (lambda (out) (pretty-print tape out)) 'replace)

(printf "Type and possible requests  ~s~%" (facts (check weather)))
(printf "Saved after 53 steps        ~s~%" (car paused))
(printf "Saved waiting for a reply   ~s~%" (inspect-state (waiting 8)))

;; Interrupt the specializer in the middle of specializing itself.
(define boot (advance (guest-call guest-mix mix-source mix-source) 1000))
(assert (not (stopped? boot)))
(checkpoint "out/bootstrap.img" boot)
