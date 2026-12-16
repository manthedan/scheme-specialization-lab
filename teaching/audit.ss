;; Independent follow-up. No discovery, lesson reader or search. Run
;; emitted guest code alongside original guest code on new small lists.
(import (chezscheme))
(load "lisp/core.ss")
(load "lisp/machine.ss")
(define (read-file-one path) (call-with-input-file path read))
(load "lisp/bootstrap.ss")
(load "challenges/inputs.ss")
;; Source lowering, shared with the original benchmark.
(load "lisp/types.ss")
(load "lisp/domains/recursive-source.ss")
(load "lisp/structural/source.ss")
(define (exact-real? x) (and (real? x) (exact? x)))
(define inputs (read-file-one (string-append "out/teaching/" (cadr (command-line)) ".scm")))
(define count 0)
(define (words n)
  (if (zero? n) '(())
      (apply append (map (lambda (w) (map (lambda (x) (cons x w)) '(-1 0 1))) (words (- n 1))))))
(define small (apply append (map words (iota 6))))
(random-seed 302723)
(define larger
  (map (lambda (i) (map (lambda (_) (- (random 41) 20)) (iota (+ 6 (modulo i 9))))) (iota 64)))
(define (audit pair)
  (let* ([e (assq (car pair) inputs)] [profile (cadr e)]
         [ds (struct-definitions (list-ref e 4) 1)]
         [f (guest-result (start (struct-original ds)))]
         [g (guest-result (start (cadr pair)))]
         [sample (case profile
                   [(numbers unique descending) (append small larger)]
                   [(positive) (map (lambda (xs) (map (lambda (x) (+ 1 (abs x))) xs)) (append small larger))]
                   [else (map (lambda (i) (car (arena-args profile (+ 1 (modulo i 14)) (+ 1000 i))))
                              (iota (+ (length small) (length larger))))])])
    (for-each (lambda (xs)
                (unless (equal? (guest-result (apply-value f xs '())) (guest-result (apply-value g xs '())))
                  (error 'audit "different results" (car e) xs))
                (set! count (+ 1 count))) sample)))
(call-with-input-file (string-append "out/teaching/" (cadr (command-line)) "-library-code.scm")
  (lambda (port)
    (let loop ([p (read port)])
      (unless (eof-object? p) (audit p) (loop (read port))))))
(printf "~a extra comparisons passed on saved code.~%" count)
