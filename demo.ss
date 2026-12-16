(load "lab.ss")

(define (save path form)
  (when (file-exists? path) (delete-file path))
  (call-with-output-file path
    (lambda (port)
      (parameterize ([pretty-line-length 110] [pretty-maximum-lines #f])
        (pretty-print form port)))))

;; Same variable names, different lexical environments.
(define saved (compose (affine 3 1) (affine 2 5)))
(save "out/closure.scm" saved)

;; All three are ordinary calls to the very same procedure.
(define residual (mix interpreter saved))
(define compiler (mix mix-source interpreter))
(define generator (mix mix-source mix-source))

(assert (equal? residual ((run compiler) saved)))
(assert (equal? compiler ((run generator) interpreter)))
(assert (equal? generator ((run generator) mix-source)))

;; Leave each result as source so you can read it, edit it, or load it.
(save "out/program.scm" `(define compiled ,(one-input residual)))
(save "out/compiler.scm" `(define compile-closure ,(one-input compiler)))
(save "out/generator.scm" `(define generate-compiler ,(one-input generator)))
(compile-file "out/program.scm" "out/program.so")

(display "Saved closure\n")
(pretty-print saved)
(display "Residual Scheme\n")
(pretty-print residual)
(printf "Interpreted at 4 -> ~s\n" (interpret saved 4))
