(load "experiments.ss")
(load "challenges/manifest.ss")
(load "challenges/common.ss")
(define (run-challenge spec)
  (let* ([name (car spec)] [src (read-one (cadr spec))] [kind (caddr spec)]
         [goal (cadddr spec)] [n (list-ref spec 4)]
         [original (original-challenge src kind)]
         [ref (challenge-work original (challenge-args kind n))]
         [plan (guard (ex [(and (who-condition? ex) (eq? (condition-who ex) 'incrementalize)) #f])
                 (discover src))])
    (unless (equal? (car ref) (challenge-answer name n)) (error 'reference "incorrect baseline" name ref))
    (if (not plan) (list name 'unsupported goal n (cadr ref) #f '())
        (let* ([code (plan-program plan)]
               [compare (lambda (args)
                          (unless (equal? (guest-result (apply guest-call original args))
                                          (guest-result (apply guest-call code args)))
                            (error 'challenge "incorrect result" name args)))]
               [work (lambda (size)
                       (let ([r (challenge-work code (challenge-args kind size))])
                         (unless (equal? (car r) (challenge-answer name size))
                           (error 'challenge "failed large input" name size))
                         (cadr r)))])
          (for-each compare (challenge-samples kind))
          (let ([costs (map work '(32 64 128))])
            (list name (if (within-target? goal costs) 'pass 'growth-miss) goal n (cadr ref) (work n) costs))))))
(define results (map run-challenge challenges))
;; Record actual scores. A baseline is a floor for the regression test,
;; never an input to selection, measurement or the growth classifier.
(define supported (filter (lambda (r) (list-ref r 5)) results))
(define passes (filter (lambda (r) (eq? 'pass (cadr r))) results))
(define faster (filter (lambda (r) (< (list-ref r 5) (list-ref r 4))) passes))
(printf "~%Scheme challenges   Work = guest transitions + collection work~%")
(printf "Challenge        Result       Target     n    Original  Generated    Growth at 64 and 128~%")
(for-each
  (lambda (r)
    (let ([costs (list-ref r 6)])
      (printf "~16a ~12a ~7a ~4d ~11d ~10a" (car r) (cadr r) (caddr r) (cadddr r) (list-ref r 4) (or (list-ref r 5) "-"))
      (unless (null? costs)
        (printf "     ~,2f×    ~,2f×" (/ (cadr costs) (car costs)) (/ (caddr costs) (cadr costs))))
      (newline)))
  results)
(printf "~a tasks, ~a compiled and correct, ~a within growth target, ~a also cheaper at the shared size.~%"
        (length results) (length supported) (length passes) (length faster))
(call-with-output-file "out/challenges.scm" (lambda (port) (pretty-print results port)) 'replace)
