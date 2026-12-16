;; The search process gets one Scheme term per line. No tiers, costs,
;; expected answers, problem identifiers or input generators.
(import (chezscheme))
(define (read-one path) (call-with-input-file path read))
(load "lisp/core.ss")
(load "challenges/manifest.ss")
(load "challenges/tiers/corpus.ss")
(call-with-output-file (if (pair? (cdr (command-line))) (cadr (command-line)) "out/dominance/sources.scm")
  (lambda (p)
    (for-each (lambda (t) (write (task-source t) p) (newline p)) all-tasks))
  'replace)
