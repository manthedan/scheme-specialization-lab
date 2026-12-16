(load "lisp/derived/range-equations.ss")

;; A successful inner search contributes a distance to a minimum.
;; Transpose to endpoint j. A start i is tested by comparing P[i] to
;; P[j]+seed-target. After the first hit its distance can only increase.
(define (win-hits defs)
  (define sig (derive-signature defs))
  (define distance? (= (car sig) 3))
  (define (inner root)
    (derive-unfold defs (car defs) (cons root (if distance? '(z d) '(z)))
      (lambda (f args)
        (derive-require (and (equal? (car args) '#(tail))
                             (or (not distance?) (equal? (caddr args) '(+ d 1))))
                        "not a unit-stride search")
        (list 'advance (cadr args))) derive-project))
  (define (outer root)
    (derive-unfold defs (cadr defs) (list root)
      (lambda (f args)
        (if (eq? f (car defs))
            (begin (derive-require (and (equal? (car args) '#(xs)) (for-all exact-real? (cdr args)))
                                   "not an independent start")
                   (cons 'start (cdr args)))
            (begin (derive-require (equal? args '(#(tail))) "not a suffix reduction") 'old)))
      derive-project))
  (define (readout)
    (if (= (length defs) 2) 'answer
        (derive-unfold defs (caddr defs) '(#(xs))
          (lambda (f args)
            (derive-require (and (eq? f (cadr defs)) (equal? args '(#(xs)))) "nonlocal readout")
            'answer)
          (lambda (op v) (rec-reject "input-dependent readout" op)))))
  (derive-require (member sig '((3 1 1) (3 1) (2 1) (2 1 1))) "expected a search and minimum")
  (let* ([empty (outer '#(nil))] [fold (outer '#(xs))] [step (inner '#(xs))]
         [stop (inner '#(nil))] [result (readout)])
    (derive-require (and (exact-real? empty) (local-term? result '(answer))
                         (derive-form? fold 'min 2) (eq? (caddr fold) 'old)
                         (pair? (cadr fold)) (eq? (caadr fold) 'start)
                         (derive-form? step 'if 3)) "not a shortest first hit")
    (let ([seed (cadadr fold)])
      (if distance?
          (begin
            (derive-require (and (equal? stop empty) (eq? (caddr step) 'd)
                                 (derive-form? (cadddr step) 'advance 1)) "unsupported distance seed")
            (let* ([next (cadr (cadddr step))] [inc (derive-linear next 'z '(item))]
                   [test (cadr step)] [closed? (and (derive-form? test 'if 3)
                                                    (equal? (cddr test) '(#f #t)))]
                   [cmp (if closed? (cadr test) test)])
              (derive-require (and (equal? (car inc) 1) (rel-number? (cadr inc) '(item))
                                   (derive-form? cmp '< 2)) "unproved prefix difference")
              (let* ([left? (equal? (cadr cmp) next)] [target (if left? (caddr cmp) (cadr cmp))]
                     [pred (if left? '(< arg z) '(< z arg))])
                (derive-require (and (or left? (equal? (caddr cmp) next)) (exact-real? target))
                                "nonconstant threshold")
                (list 'hit (cadr inc) (- seed target) (if closed? (list 'if pred #f #t) pred)
                      (- (caddr (cadr fold)) 1) empty result))))
          (begin
            ;; A failed tail adds only nonnegative cost to the sentinel.
            (derive-require (and (> seed 0)
                                 (equal? stop `(if (if (< 0 z) #f #t) 0 ,empty))
                                 (equal? step '(if (if (< 0 z) #f #t) 0 (+ 1 (advance (- z item))))))
                            "unknown remaining-budget recurrence")
            (list 'hit 'item (- seed) '(if (< arg z) #f #t) 0 empty result))))))

(define (window-spec defs)
  (or (derive-try (lambda () (win-fixed defs)))
      (derive-try (lambda () (win-range defs)))
      (derive-try (lambda () (win-counted defs)))
      (win-hits defs)))
