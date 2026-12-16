(load "experiments.ss")
(load "lisp/resumptions.ss")
(load "lisp/regex/parse.ss")
(load "lisp/meta/stage.ss")
(define regex-source (read-one "lisp/regex/matcher.scm"))
(define regex-reader (infer-reader regex-source))
(define regex-language (staged-reader-body regex-reader))
(define regex-interpreter (resumable-program regex-language))
(define regex-compiler (resumption-compiler regex-language))
(load "lisp/forward.ss")

;; Keep the intermediate programs for inspection and cost comparisons.
;; A finite search miss still leaves a linear suffix fold.
(define-record-type regex-plan (fields start staged fold finite forward))
(define (compile-regex pattern . options)
  (define (attempt thunk) (guard (ex [(discovery-miss? ex) #f]) (thunk)))
  (unless (<= (length options) 1) (error 'compile-regex "expected at most one match mode"))
  (let* ([start (regex-start (regex-tree pattern (if (null? options) 'full (car options))))]
         [staged (specialize-resumptions regex-compiler start)]
         [fold (discover (resumptions-source staged))])
    (unless (and (recursive-plan? fold) (verified-updates? fold))
      (rec-reject "expected a checked recursive summary" pattern))
    (let* ([finite (attempt (lambda () (finite-summary fold)))]
           [forward (and finite (forward-stream finite))])
      (make-regex-plan start staged fold finite forward))))

(define (regex-program p)
  (if (regex-plan-forward p) (forward-program (regex-plan-forward p))
      (plan-program (or (regex-plan-finite p) (regex-plan-fold p)))))
(define (regex-match? p text)
  (guest-result (guest-call (regex-program p) (regex-input text))))
(define (regex-interpret pattern text . options)
  (unless (<= (length options) 1) (error 'regex-interpret "expected at most one match mode"))
  (let ([tree (regex-tree pattern (if (null? options) 'full (car options)))])
    (guest-result (guest-call regex-interpreter (regex-input text) (regex-start tree)))))

;; Standalone Chez on strings. The guest and the native loop use the
;; same checked step and final readout. No pattern or interpreter at run time.
(define (regex-scheme p)
  (let ([f (regex-plan-forward p)] [q (or (regex-plan-finite p) (regex-plan-fold p))])
    (if f
        `(lambda (text)
           (let* (,@(if (bit-forward? f) '((bit-member? bitwise-bit-set?) (bits-and bitwise-and)) '())
                  [push ,(forward-step-source f)] [finish ,(forward-read-source f)])
             (let scan ([i 0] [s ,(forward-initial f)])
               (if (= i (string-length text)) (finish s)
                   (scan (+ i 1) ((push s) (char->integer (string-ref text i))))))))
        `(lambda (text)
           (let ([push ,(summary-step-source q)] [finish ,(summary-read-source q)])
             (let scan ([i (string-length text)] [s ',(summary-empty q)])
               (if (= i 0) (finish s)
                   (scan (- i 1) ((push (char->integer (string-ref text (- i 1)))) s)))))))))

;; A streaming client holds a single integer. Reuse it with the same
;; plan for the next chunk, or fork it for another suffix.
(define (regex-initial p)
  (unless (regex-plan-forward p) (error 'regex-initial "no forward plan within budget"))
  (forward-initial (regex-plan-forward p)))
(define (regex-stream p state)
  (let ([f (regex-plan-forward p)])
    (unless f (error 'regex-stream "no forward plan within budget"))
    (unless (if (bit-forward? f) (in-mask? state (vector-length (bit-forward-rows f)))
                (and (fixnum? state) (<= 0 state) (< state (vector-length (forward-masks f)))))
      (error 'regex-stream "state outside this machine" state))
    f))
(define (regex-feed p state text)
  (let* ([f (regex-stream p state)] [push (forward-step-source f)])
    (fold-left (lambda (s item) (guest-result (guest-call push s item))) state (regex-input text))))
(define (regex-finish? p state)
  (guest-result (guest-call (forward-read-source (regex-stream p state)) state)))
