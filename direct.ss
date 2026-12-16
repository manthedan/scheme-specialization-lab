(load "research-lab.ss")

;; No old search is performed unless the comparison was requested.
(define compare? (member "--compare" (command-line)))
(define budget 256)
(define (choose n k)
  (let loop ([i 1] [r 1])
    (if (> i k) r (loop (+ 1 i) (quotient (* r (+ (- n k) i)) i)))))
(define (save-direct name data)
  (call-with-output-file (string-append "out/direct-" name ".scm")
    (lambda (out) (pretty-print data out)) 'replace))

;; The comparison counts actual completed work on small examples. For
;; large ones run the old search to its cap and check the precise error.
(define (control m expected)
  (guard (e [(and (> expected budget) (who-condition? e) (eq? 'guest (condition-who e))
                  (irritants-condition? e) (equal? '(fact-limit) (condition-irritants e)))
             'fact-limit])
    (let* ([p (learn-machine m budget)] [f (factor-machine p)])
      (assert (= (length (learned-facts p)) expected))
      (assert (<= expected budget))
      (+ (learning-work p) (factored-work f)))))

(define (experiment-row family constructor width)
  (let* ([m (constructor width)] [p (discover-direct m budget budget)]
         [q (direct-machine p)] [trace (direct-trace p)]
         [expected (choose width (quotient width 2))])
    (assert q)
    (assert (= width (atoms q) (length (direct-facts p))))
    (assert (and (= 1 (length trace)) (= width (list-ref (car trace) 3))))
    (printf "~a  ~s  ~s  ~s  ~s  ~s  ~s" family width (atoms m) expected
            (caar trace) (atoms q) (direct-work p))
    (when compare? (printf "  ~s" (control m expected)))
    (newline)
    (flush-output-port (current-output-port))
    p))

(printf "All runs use a ~s-fact cap. Old test counts are combinatorial.~%" budget)
(printf "Family / width / input points / old tests / probe / direct bits / direct work~a~%"
        (if compare? " / old work or stop" ""))
(define (register-row w) (experiment-row 'register half-register w))
(define (packet-row w) (experiment-row 'packet packet-machine w))
(for-each register-row '(2 4 6))
(define eight (register-row 8))
(for-each register-row '(10 12))
(for-each packet-row '(4 8 16 32))
(define large (packet-row 64))
(save-direct "register" (direct-machine eight))
(save-direct "packet" (direct-machine large))

;; Reapply the same guest algorithm to its result. These two reductions
;; follow different evidence on the second pass, without a test table.
(define (again plan)
  (let* ([q (direct-machine plan)] [p (discover-direct q budget budget)])
    (assert (and (direct-machine p) (= (atoms q) (atoms (direct-machine p)))))
    ;; A bijection on the individual bits plus the checked simulation
    ;; proves isomorphism, including when the input order changes.
    (assert (equal? (list-sort < (map cdr (direct-inputs p))) (map singleton (iota (atoms q)))))
    (printf "Repeat on ~s bits via ~s, ~s work, isomorphic. Same literal data? ~s~%"
            (atoms q) (caar (direct-trace p)) (direct-work p) (equal? q (direct-machine p)))
    p))
(assert (equal? (direct-machine eight) (direct-machine (again eight))))
(again large)

;; Use the projected transfer compiler and the ordinary guest block
;; interpreter. Save only a compact analyzer with a dynamic future block.
(define q (direct-machine large))
(define residual (compile-transfer q))
(define query (query-program q (unary-program (car residual))))
(define initial (direct-input large 1))
(define focused (measured-retarget large (packet-goal 64 zero?)))
(assert (eq? (cdar focused) (cdr q)))
(assert (= 1 (bitwise-bit-count (caar focused))))
(define focused-query (query-program (car focused) (unary-program (car residual))))
;; Point 2 represents a packet addressed only to port 1.
(define one (direct-input large (singleton 2)))
(assert (guest-result (guest-call query one '())))
(assert (not (guest-result (guest-call focused-query one '()))))
(printf "Asked about port zero alone in ~s work. Same transfer code, different answer.~%" (cadr focused))
(define code '((repeat ((either (rotate) (exchange)))) dispatch))
(define answer (measured query initial code))
(assert (car answer))
(save-direct "transfer" (car residual))
(checkpoint "out/direct-query.img" (advance (guest-call query initial)))
(printf "Compiled the 64-bit transfer in ~s work after bootstrap. Loop query ~s in ~s work.~%"
        (cadr residual) (car answer) (cadr answer))
