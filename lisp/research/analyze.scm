;; A program is a block of primitive symbols, (either block block)
;; and (repeat block). Repeat means any finite number of iterations.
;; This guest program also runs on its own learned representation.
(lambda (step)
  (rec run (block)
    (lambda (before)
      (if (null? block) before
          (let ((op (car block))
                (after
                 (if (symbol? op) (step (cons op before))
                     (if (eq? (car op) 'either)
                         (bits-or (run (car (cdr op)) before)
                                  (run (car (cdr (cdr op))) before))
                         (if (eq? (car op) 'repeat)
                             ((rec close (known)
                                (let ((more (bits-or known (run (car (cdr op)) known))))
                                  (if (= more known) known (close more)))) before)
                             (fail op))))))
            (run (cdr block) after))))))
