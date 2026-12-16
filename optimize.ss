(load "experiments.ss")
(define (checked-core path) (core (expression (check (read-one path)))))
(define ranges (checked-core "examples/ranges.lisp"))
(printf "Unknown draw with a known range~%")
(pretty-print (collapse/basic ranges))
(pretty-print (collapse ranges))
(printf "From the saved draw onward~%")
(pretty-print (specialize-rest (advance (start-core ranges '()))))

(define sequence (checked-core "examples/sequence.lisp"))
(define seeds (world 8 '() 0 '(("a" . 2) ("b" . 5))))
(printf "~%Term 12 with seeds 2 and 5 (result, transitions, additions)~%")
(for-each
  (lambda (case*)
    (let ([stats (measure (start-core (cdr case*) '()) seeds '+)])
      (printf "  ~a  ~s~%" (car case*) stats)))
  (list (cons 'source sequence)
        (cons 'unfolded (core (collapse/basic sequence)))
        (cons 'shared (core (collapse sequence)))))
(pretty-print (collapse sequence))

(define text (make-string 2048 #\a))
(printf "~%UTF-8 search on 2,048 copies of a~%")
(printf "Pattern bytes    Setup comparisons    Naive probes    DFA transitions~%")
(for-each
  (lambda (m)
    (let* ([pat (string-append (make-string (- m 1) #\a) "b")]
           [cost 0]
           [machine (parameterize ([observe-static-op
                                    (lambda (op) (when (eq? op '=) (set! cost (+ cost 1))))])
                      (specialize-search pat))]
           [term (match-term (bytes-of pat) (bytes-of text))]
           [slow (measure (start-core term '()) #f '=)]
           [fast ((measured-scanner machine) text)])
      (assert (eq? (eq? #t (car slow)) (car fast)))
      (printf "~13d~21d~16d~19d~%" m cost (caddr slow) (cdr fast))))
  '(4 8 16 32))

(call-with-output-file "out/search.scm"
  (lambda (out)
    (write `(define contains-aaab? ,(scanner-source (specialize-search "aaab"))) out)
    (newline out)) 'replace)
