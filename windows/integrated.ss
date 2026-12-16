;; Cross the isolation boundary only after the measurements. Require
;; normal discovery to select the exact plans and reject edited code.
(load "experiments.ss")
(define (read-all path)
  (call-with-input-file path
    (lambda (p)
      (let loop ([rows '()])
        (let ([r (read p)]) (if (eof-object? r) (reverse rows) (loop (cons r rows))))))))
(define sources (append (read-all "out/windows/sources.scm") (read-one "windows/examples.scm")))
(for-each
  (lambda (e)
    (let ([p (cadr e)] [source (list-ref sources (car e))])
      (assert (equal? p (discover source)))
      (assert (equal? (plan-program p) (vector-ref p 3)))
      (for-each
        (lambda (index)
          (let ([bad (vector-copy p)])
            (vector-set! bad index #f)
            (assert (not (verified-derived? bad)))
            (assert (guard (ex [else #t]) (plan-program bad) #f))))
        '(2 3))))
  (read-all "out/windows/plans.scm"))
(display "Isolated and default window plans agree. Corrupted plans rejected.\n")
