;; Follow-up check on serialized programs from make transfer. No
;; discovery, optimizer or code generator is loaded in this process.
;; The oracle evaluates trusted locally generated Scheme source.
(import (chezscheme))
(load "lisp/core.ss")
(load "lisp/machine.ss")
(define (read-all path)
  (call-with-input-file path
    (lambda (p)
      (let loop ([seen '()])
        (let ([v (read p)])
          (if (eof-object? v) (reverse seen) (loop (cons v seen))))))))
(define first "challenges/transfer/first/")
(define sources (car (read-all (string-append first "test.scm"))))
(define wins (filter (lambda (r) (eq? 'win (caddr r)))
                     (read-all (string-append first "test-results.scm"))))
(define programs (read-all "out/transfer/test-programs.scm"))
(assert (equal? (map car wins) (map car programs)))
(assert (= 65 (length programs)))
;; A separate deterministic input stream. Fix length at 12 for the
;; first 24 probes so that length alone cannot account for variation.
(random-seed 872891)
(define inputs
  (map (lambda (i)
         (let ([n (if (< i 24) 12 (+ 6 i -24))])
           (map (lambda (_) (- (random 31) 15)) (iota n))))
       (iota 32)))
(define same '())
(for-each
  (lambda (entry)
    (let* ([id (car entry)] [src (cadr (list-ref sources (- id 1)))]
           [oracle (eval `(let () ,@(cdr src) solve) (environment '(chezscheme)))]
           [compiled (advance (start (caddr entry)))]
           [answers
             (map (lambda (xs)
                    (let ([actual (advance (apply-value (cadr compiled) xs '()))]
                          [expected (oracle xs)])
                      (unless (equal? actual (list 'done expected))
                        (error 'audit "wrong result" id xs expected actual))
                      expected)) inputs)])
      (when (for-all (lambda (v) (= v (car answers))) (list-head answers 24))
        (set! same (cons id same)))))
  programs)
(printf "~d comparisons passed in a runtime-only process. No variation detected on length-12 probes for ~s.~%"
        (* (length inputs) (length programs)) (reverse same))
