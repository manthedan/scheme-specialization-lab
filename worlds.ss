;; A fresh process. All answers to clock and file requests are already
;; captured in the two images. Compiling the rest cannot ask for them again.
(load "experiments.ss")

(define pure (restore "out/factorial.img"))
(define am (restore "out/morning.img"))
(define pm (restore "out/evening.img"))
(define code (specialize-rest am))
(define native (run (native-body code)))
(define replayed (replay (restore "out/clock.img") (read-one "out/morning.tape")))
(assert (= 40320 (specialize-rest pure) (cadr (advance pure))))
(assert (= 42 (native 5) (cadr (resume am 5)) replayed))
(assert (= 72 (native 7) (cadr (resume am 7))))
(assert (= 45 (cadr (resume (resume pm 5) 3))))
(printf "~%Restored factorial          ~a~%" (cadr (advance pure)))
(printf "Morning continuation        ~s~%" code)
(printf "Evening continuation        ~s~%" (specialize-rest pm))
(printf "Fork with readings 5 and 7  ~s~%" (map native '(5 7)))
(printf "Morning tape replay         ~a~%~%" replayed)

(for-each
  (lambda (modes)
    (let* ([p (tower (expression (check weather)) modes)]
           [source (record-run (tower-start p 0) morning)]
           [residual (collapse p)]
           [result (record-run (start residual) morning)])
      (assert (equal? source result))
      (printf "Layers ~s  =>  ~s~%" modes (car result))
      (when (memq 'trace modes)
        (printf "  Arithmetic events ~s~%"
                (map cadr (filter (lambda (e) (eq? (car e) 'trace)) (cadr result)))))))
  '((plain plain) (dual plain) (trace plain) (dual trace)))
(printf "~%Polynomial evaluator transitions at x = 5~%")
(for-each
  (lambda (modes)
    (let* ([t (tower polynomial modes)] [code (collapse t)])
      (printf "  ~a layer(s)   ~a before, ~a after~%" (length modes)
              (count-steps (tower-start t 5))
              (count-steps (tower-start (core code) 5)))))
  '(() (plain) (plain plain)))

(define guest-results (read-one "out/generated.scm"))
(assert (equal? (car guest-results) (mix mix-source mix-source)))
(assert (equal? (cadr guest-results) (mix mix-source interpreter)))
(assert (equal? (caddr guest-results) (native-body code)))
(printf "~%Generator, compiler and program match the original lab exactly.~%")
