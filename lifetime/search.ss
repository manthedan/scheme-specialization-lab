(load "lifetime/isolated.ss")
(define (inputs file)
  (call-with-input-file file
    (lambda (p)
      (let loop ([out '()])
        (let ([e (read p)]) (if (eof-object? e) (reverse out) (loop (cons e out))))))))
(define sources (append (inputs "out/lifetime/sources.scm")
                        (read-one "windows/examples.scm") (read-one "lifetime/examples.scm")))
(call-with-output-file "out/lifetime/plans.scm"
  (lambda (p)
    (for-each (lambda (s i)
                (let ([plan (derive-try (lambda () (discover-lifetime s)))])
                  (when plan
                    (assert (portable? plan))
                    (pretty-print (list i plan) p))))
              sources (iota (length sources)))) 'replace)
(assert-isolated)
