(load "experiments.ss")
(define variance-expr (read-one "examples/variance.lisp"))
(define weighted-expr (read-one "examples/weighted.lisp"))
(define variance-plan (incrementalize variance-expr 'cons))
(define weighted-plan (incrementalize weighted-expr 'cons))

(printf "Active domains   ~s~%" (map domain-name standard-domains))
(parameterize ([on-proof (lambda (name op v) (printf "  ~s proves (~s ...) => ~s~%" name op v))])
  (pretty-print
    (collapse (core '(let ((x (random 6)))
                       (if (= (+ (* 2 x) 1) 4) (trace 99) (trace 7))))))
  (pretty-print
    (collapse-under '(if (< (+ x y) 5) (if (< (+ (* 2 x) (* 2 y)) 10) x 99) y)
                    '((x int 0 8) (y int 0 8)))))
(define (show-plan p)
  (printf "~%Source  ~s~%" (vector-ref p 1))
  (for-each
    (lambda (slot row step)
      (printf "  ~s = sum ~s    next ~s~%" slot (poly-code row values) step))
    (summary-slots p) (summary-basis p) (summary-updates p))
  (printf "Readout~%") (pretty-print (summary-query p)))
(show-plan variance-plan)
(show-plan weighted-plan)
(using-domains (cons (summary-domain 'weight weighted-plan) standard-domains)
  (lambda ()
    (let* ([v (analyze '(cons (random 6) '(1 2 3)))]
           [slots (component v 'weight)])
      (printf "Unknown new head   slot ranges ~s    answer ~a~%"
              (map (lambda (v) (component v 'interval)) slots)
              (ai-constant (summary-fact weighted-plan slots))))))

(printf "Specialized weighted query~%")
(pretty-print (specialize-summary weighted-plan '(cons (random 6) '(1 2 3))))

;; Compare producing every intermediate answer. Both sides execute ordinary
;; guest programs. Count CEK transitions including calls and actual reads.
(define batch (batch-source variance-expr))
(define step-source (summary-step-source variance-plan))
(define read-source (summary-read-source variance-plan))
(define (meter f . args) (measure (apply guest-call f args) morning '+))
(printf "~%Variance after every insertion     CEK transitions~%")
(printf "Items    Full rescans    Synthesized updates and reads~%")
(let loop ([n 1] [xs '()] [s (summary-empty variance-plan)] [slow 0] [fast 0])
  (when (<= n 128)
    (let* ([new-xs (cons n xs)] [batch-result (meter batch new-xs)]
           [update (meter step-source n s)] [readout (meter read-source (car update))]
           [a (+ slow (cadr batch-result))] [b (+ fast (cadr update) (cadr readout))])
      (assert (= (car batch-result) (car readout)))
      (when (memv n '(8 16 32 64 128))
        (printf "~5d    ~12d    ~12d~%" n a b))
      (loop (+ n 1) new-xs (car update) a b))))

;; Keep the compiled closure and three numbers. No history or discovery
;; code is needed to resume it in the next process.
(checkpoint "out/variance.img"
  (advance
    (start `(let ((old ',(summarize variance-plan '(1 2 3)))
                  (push ,step-source) (query ,read-source))
              (lambda (item) (query (push item old)))))))
