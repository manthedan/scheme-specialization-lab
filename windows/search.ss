(load "windows/isolated.ss")
(define (collect stream)
  (let loop ([xs '()])
    (let ([x (read stream)])
      (if (eof-object? x) (reverse xs) (loop (cons x xs))))))
(define sources (call-with-input-file "out/windows/sources.scm" collect))
(define extra (read-one "windows/examples.scm"))
(call-with-output-file "out/windows/plans.scm"
  (lambda (out)
    (for-each
      (lambda (src i)
        (let ([p (derive-try (lambda () (window-plan src)))])
          (when p
            (assert (portable? p))
            (pretty-print (list i p) out))))
      (append sources extra) (iota (+ (length sources) (length extra)))))
  'replace)
(assert-isolated)
