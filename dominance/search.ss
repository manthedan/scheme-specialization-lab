(load "dominance/isolated.ss")
(call-with-input-file "out/dominance/sources.scm"
  (lambda (in)
    (call-with-output-file "out/dominance/plans.scm"
      (lambda (out)
        (let loop ([i 0] [n 0])
          (let ([src (read in)])
            (if (eof-object? src)
                (printf "Isolated solver accepted ~d of ~d sources.~%" n i)
                (let ([p (derive-try (lambda () (isolated-plan src)))])
                  (when p
                    (assert (portable? p))
                    (pretty-print (list i p) out))
                  (loop (add1 i) (if p (add1 n) n)))))))
      'replace)))
(assert-isolated)
