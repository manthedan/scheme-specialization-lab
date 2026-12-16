;; Hand the pure arithmetic fragment back to the original self-applicable
;; specializer. The compiler that runs here comes from projection three.
(define generate (run (mix mix-source mix-source)))
(define generated-compiler (run (generate interpreter)))
(define (native-body e)
  (define (check e)
    (cond [(or (number? e) (eq? e 'x)) #t]
          [(and (list? e) (pair? e) (memq (car e) '(+ - * < if))
                (= (length e) (if (eq? (car e) 'if) 4 3))) (for-all check (cdr e))]
          [else #f]))
  (unless (check e) (error 'native-body "expected pure unary arithmetic" e))
  (generated-compiler (list e '(x . input))))
