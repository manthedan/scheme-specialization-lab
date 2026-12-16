(import (chezscheme))
(load "lisp/core.ss")
(load "lisp/machine.ss")
;; No learner, original relation, specializer or compiler in this process.
(define query (cadr (restore "out/learned-query.img")))
(define answers
  (map (lambda (block)
         (let ([result (advance (apply-value query block '()))])
           (assert (eq? (car result) 'done))
           (cadr result)))
       '((rotate) ((repeat (rotate))) ((repeat ((either (rotate) (swap)))) copy-or))))
(assert (equal? answers '(#f #t #t)))
(printf "Restarted the saved analyzer with three new blocks. Answers ~s.~%" answers)
