;; Run in a fresh Chez process. Only the plain definition is passed to
;; either compiler. Host eval is restricted to the trusted local generator.
(load "experiments.ss")
(load "challenges/common.ss")
(define phase (cadr (command-line)))
(define dir (caddr (command-line)))
(define (path suffix) (string-append dir "/" phase suffix))
(define train? (equal? phase "train"))
(define entries (read-one (path ".scm")))
(assert (= (if train? 20 80) (length entries)))
(define (words n)
  (if (zero? n) '(())
      (apply append (map (lambda (w) (map (lambda (v) (cons v w)) '(-1 0 1))) (words (- n 1))))))
(define samples
  (append (apply append (map words '(0 1 2 3)))
          '((2 -3 1 0 -1 4) (1 2 3 -3 -2 -1) (2 0 0 2 3) (0 1/2 -1 3))))
(define (signal n variant)
  (let ([pattern (if (= variant 0) '#(0 -1 3 2 5 -1 0 1) '#(-3 -2 0 -1 2 1 3 0))])
    (map (lambda (i) (vector-ref pattern (modulo i 8))) (iota n))))
(define (now) (current-time 'time-monotonic))
(define (us t)
  (let ([dt (time-difference (now) t)])
    (+ (* 1000000 (time-second dt)) (quotient (time-nanosecond dt) 1000))))
(define (check got expected)
  (unless (equal? got expected) (error 'mismatch "reference disagreement" got expected)))
(define (previous src)
  (guard (e [(discovery-miss? e) #f]) (discover-before-transfer src)))
(define (enhanced src)
  (guard (e [(discovery-miss? e) (condition-message e)]) (discover src)))
(define (run src)
  (let* ([old (previous src)]
         [t0 (now)] [p (enhanced src)] [code (and (vector? p) (plan-program p))]
         [setup (us t0)] [defs (struct-definitions src 1)] [orig (struct-original defs)]
         [oracle (eval `(let () ,@(cdr src) solve) (environment '(chezscheme)))]
         [shared (lambda (program n)
                   (let* ([xs (signal n 0)] [start (now)] [a (challenge-work program (list xs))]
                          [time (us start)])
                     (check (car a) (oracle xs))
                     (list (cadr a) time)))]
         [before8 (shared orig 8)] [before (shared orig 10)])
    (if (not code)
        (list 'declined (car before8) (car before) p)
        (let* ([after8 (shared code 8)] [after (shared code 10)]
               [sweep (lambda (i)
                        (map (lambda (n) (cadr (challenge-work code (list (signal n i))))) '(32 64 128)))]
               [a (sweep 0)] [b (sweep 1)])
          (unless old
            (assert (and (eq? 'path-summary (vector-ref p 0)) (verified-transfer? p))))
          (for-each (lambda (xs)
                      (let ([expected (oracle xs)])
                        (check (guest-result (guest-call orig xs)) expected)
                        (check (guest-result (guest-call code xs)) expected))) samples)
          (list (cond [old 'existing]
                      [(not (and (within-target? 'linear a) (within-target? 'linear b))) 'growth-miss]
                      [(>= (car after) (car before)) 'not-cheaper] [else 'win])
                (car before8) (car before) (car after8) (car after)
                (if old 0 (length (vector-ref p 2))) a b
                (list setup (cadr before) (cadr after)) (plan-report p) code)))))

(define (evaluate src)
  (guard (e [else
             (let ([type (if (and (who-condition? e) (eq? 'mismatch (condition-who e)))
                             'wrong 'error)])
               (printf "~a ~a~%" type e) (list type 0 0 "check failed"))])
    (run src)))
(define results
  (map (lambda (i row)
         (let ([r (evaluate (cadr row))])
           (cons (+ 1 i) (cons (car row) r))))
       (iota (length entries)) entries))
(define (save suffix proc)
  (call-with-output-file (path suffix)
    (lambda (out) (for-each (lambda (r) (proc r out) (newline out)) results)) 'replace))
;; Stable rows for replay. Wall times and generated code are saved separately.
(save "-results.scm" (lambda (r out) (write (if (> (length r) 6) (list-head r 10) r) out)))
(save "-programs.scm" (lambda (r out)
                        (when (> (length r) 6)
                          (pretty-print (cons (car r) (list-tail r 11)) out))))
(save "-timing.scm" (lambda (r out)
                      (when (> (length r) 6) (write (cons (car r) (list-ref r 10)) out))))
(for-each
  (lambda (g)
    (let ([rs (filter (lambda (r) (or (eq? g 'all) (eq? g (cadr r)))) results)])
      (define (count-status status) (length (filter (lambda (r) (eq? status (caddr r))) rs)))
      (unless (null? rs)
        (printf "~a ~a  ~d programs, ~d wins, ~d declined, ~d existing, ~d growth misses, ~d slower, ~d incorrect, ~d errors.~%"
                phase g (length rs) (count-status 'win) (count-status 'declined) (count-status 'existing)
                (count-status 'growth-miss) (count-status 'not-cheaper) (count-status 'wrong) (count-status 'error)))))
  '(extrema totals combined stretch all))
(when (exists (lambda (r) (memq (caddr r) '(wrong error))) results) (exit 1))
