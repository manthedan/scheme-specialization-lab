;; All these passes consume a lowered definition list. A refusal is
;; local to the representation, and a genuine compiler error propagates.
(define (derive-require ok why)
  (unless ok (rec-reject why 'derived)))
(define (derive-try thunk)
  (guard (ex [(discovery-miss? ex) #f]) (thunk)))
(define (derive-form? x op n)
  (and (pair? x) (eq? (car x) op) (= (length (cdr x)) n)))
(define (derive-signature defs)
  (map (lambda (d) (length (cadr d))) defs))
(define (derive-subst e env)
  (cond [(symbol? e) (cond [(assq e env) => cdr] [else e])]
        [(pair? e) (cons (car e) (map (lambda (x) (derive-subst x env)) (cdr e)))]
        [else e]))
(define (derive-tuple args)
  (fold-right (lambda (v tail) (list 'cons v tail)) ''() args))
(define (derive-slot tuple i)
  (if (zero? i) (list 'car tuple) (derive-slot (list 'cdr tuple) (sub1 i))))
(define (derived-plan kind defs proof code)
  (define (resolved? e)
    (if (pair? e) (and (resolved? (car e)) (resolved? (cdr e))) (not (vector? e))))
  (derive-require (resolved? code) "unresolved list observation")
  (derive-require (null? (free (core code))) "unbound residual variable")
  (vector kind defs proof code))
