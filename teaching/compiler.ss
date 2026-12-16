;; Offline use: the library contains data, never code to eval.
(load "teaching/source.ss")
(load "teaching/functions.ss")
(load "teaching/events.ss")

;; A lesson is independently checked in the context of every new use.
(define (instantiate task lesson)
  (case (car lesson)
    [(responses) (instantiate-function task lesson)]
    [(events) (instantiate-events task lesson)]
    [else (refuse "unknown abstract domain")]))
(define on-library-check (make-parameter (lambda (_) (void))))
(define (apply-library src library)
  (and (pair? library)
       (attempt-rule
         (lambda ()
           (let ([task (teaching-task src)])
             (exists (lambda (lesson)
                       ((on-library-check) lesson)
                       (attempt-rule (lambda () (list lesson (instantiate task lesson)))))
                     library))))))

;; Both the interactive lab and the benchmark give existing plans and
;; saved lessons priority over a newly discovered cache schedule.
(define (select-with-lessons src library on-plan on-lesson)
  (cond [(attempt-rule (lambda () (discover-before-refinement src))) => on-plan]
        [(apply-library src library) => on-lesson]
        [(and (recursive-source? src)
              (attempt-rule (lambda () (discover-refinement src)))) => on-plan]
        [else #f]))
(define (discover-with-lessons src library)
  (select-with-lessons src library (lambda (p) (list 'original (plan-program p))) values))
