;; Run after search in another fresh process. Check the saved programs
;; and every admissible layout against both original evaluators.
(load "dominance/isolated.ss")
(define (morning op arg) (error 'measurement "unexpected effect" op arg))
(load "challenges/manifest.ss")
(load "challenges/inputs.ss")
(load "challenges/common.ss")
(load "challenges/oracle.ss")
(load "challenges/tiers/corpus.ss")
(load "challenges/tiers/report.ss")
(define (read-rows path)
  (call-with-input-file path
    (lambda (p)
      (let loop ([xs '()])
        (let ([x (read p)]) (if (eof-object? x) (reverse xs) (loop (cons x xs))))))))
(define plans (read-rows "out/dominance/plans.scm"))
(define (field p key) (cadr (assq key (vector-ref p 2))))
(define (task-of entry) (list-ref all-tasks (car entry)))
(define (label entry) (task-name (task-of entry)))
(define (group? p) (eq? 'grouped-scan (vector-ref p 0)))
(define (selected p)
  (find (lambda (s) (equal? (car s) (field p 'selected))) (field p 'layouts)))
(define (without-order p)
  (let ([layout (assoc '(< >) (field p 'layouts))])
    (assert (eq? (cadr layout) 'rescan))
    (group-program (vector-ref p 2) layout)))
(define (without-age p)
  (group-program (cons '(summary bounds) (vector-ref p 2)) (selected p)))
(define (codes p)
  (if (group? p)
      (append (map (lambda (layout) (group-program (vector-ref p 2) layout)) (field p 'layouts))
              (if (memq (field p 'summary) '(earliest latest)) (list (without-age p)) '()))
      (list (vector-ref p 3))))
(define cases
  (append (tiny-words '(-2 0 1/2 3) 5)
          '((1000002 1000003 1000001) (1 2 3 4 5 6 7) (8 6 6 6 4 2 -9)
            (1/4 -3 0 1 -2 -3 4) (5 5 5 5 5 5 5) (0 -1 -2 -3 -4 -5))))
(define checked 0)
(define runs 0)
(define (differential src p)
  (define defs (vector-ref p 1))
  (define original (struct-original defs))
  (define alternatives (codes p))
  (assert (equal? (isolated-plan src) p))
  (assert (member (vector-ref p 3) alternatives))
  (for-each
    (lambda (xs)
      (let ([want (reference-eval defs #f (list xs))])
        (assert (equal? want (guest-result (guest-call original xs))))
        (for-each (lambda (code)
                    (let ([v (guest-result (guest-call code xs))])
                      (unless (equal? v want) (error 'differential "wrong output" src xs v want code))
                      (set! runs (add1 runs)))) alternatives)
        (set! checked (add1 checked))))
    cases))
(assert (equal? (map label plans) '(slice-minima histogram increasing-triplet)))
(for-each (lambda (entry) (differential (task-source (task-of entry)) (cadr entry))) plans)

;; The solver sees order semantics, including differently spelled updates.
;; Probe positive/negative slopes, multiplicities, caps and both directions.
(define (slice op update reward seed initial)
  `(begin
     (define (grow xs prior age)
       (if (null? xs) 0
           (let ((value ,update))
             (,op (grow (cdr xs) value (+ age 1)) ,reward))))
     (define (compute xs)
       (if (null? xs) 0 (,op (grow xs ,seed ,initial) (compute (cdr xs)))))))
(define (choice guard update k)
  `(begin
     (define (seek vs threshold left)
       (cond ((= left 0) #t) ((null? vs) #f)
             (else (or (seek (cdr vs) threshold left)
                       (and ,guard (seek (cdr vs) ,update (- left 1)))))))
     (define (solve vs) (seek vs 1/2 ,k))))
(define variants
  (list
    (list 'sum-squares '(>) 'count
          (slice '+ '(if (< (car xs) prior) (car xs) prior) '(* value value) '(car xs) 0))
    (list 'sum-weighted-max '(<) 'moments
          (slice '+ '(if (< prior (car xs)) (car xs) prior) '(* age value) -4 -2))
    (list 'signed-reward '(<) 'bounds
          (slice 'max '(max prior (car xs)) '(+ (* value age) 7) '(car xs) 0))
    (list 'opposite-age '(>) 'latest
          (slice 'min '(min (* 2 (car xs)) prior) '(+ value (* 3 age)) 5 -4))
    (list 'decreasing 'max '(= >) (choice '(> threshold (car vs)) '(car vs) 3))
    (list 'nondecreasing 'min '(< =) (choice '(<= threshold (car vs)) '(car vs) 4))
    (list 'one-step 'min '(< =) (choice '(< threshold (car vs)) 'threshold 1))))
(for-each
  (lambda (row)
    (let* ([src (cadddr row)] [p (isolated-plan src)])
      (assert (equal? (cadr row) (field p (if (group? p) 'selected 'merge))))
      (assert (equal? (caddr row) (field p (if (group? p) 'summary 'simulates))))
      (differential src p)))
  variants)

;; A generic, unordered group-by is correct here but has no linear
;; schedule. A test over signed values alone would not prove otherwise.
(define identity-update (slice '+ 'prior 'value '(car xs) 0))
(define rejections
  (list identity-update
        (choice '(= threshold (car vs)) '(car vs) 3)
        (choice '(not (= threshold (car vs))) '(car vs) 3)
        (choice '(< threshold (car vs)) '(+ threshold (car vs)) 3)
        (slice '+ '(min prior (car xs)) '(* age age) '(car xs) 0)
        (slice '+ '(+ prior (car xs)) 'value '(car xs) 0)
        (slice '+ '(min prior (car xs)) 'value '(- 1 (car xs)) 0)))
(for-each (lambda (src) (assert (not (derive-try (lambda () (isolated-plan src)))))) rejections)
;; Exercise the layout checker directly on an identity transition. A
;; repeated key anywhere in the suffix can require an update.
(let* ([proof (group-analysis (struct-definitions identity-update 1))]
       [options (cadr (assq 'layouts proof))])
  (assert (= 3 (length options)))
  (assert (for-all (lambda (s) (eq? 'rescan (cadr s))) options)))
(assert (not (layout-check? '(cons new rows) '(< >) '((< . stay) (= . join) (> . join)) '(1 0 2))))
(assert-isolated)
(printf "~d input comparisons, ~d generated runs, ~d declined near misses.~%" checked runs (length rejections))
