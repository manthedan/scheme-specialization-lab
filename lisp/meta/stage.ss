;; Infer the annotations of a small two-input interpreter from plain
;; expressions. The interface fixes s as static data and x as future
;; input. Control, projections, lifts and residual operations are inferred.
(define (infer-staging body)
  (define pure '(eq? cons assq number? symbol? pair? null? car cdr))
  (define (static? e)
    (cond [(eq? e 's) #t] [(eq? e 'x) #f]
          [(not (pair? e)) (rec-reject "expected s, x, or a quoted literal" e)]
          [(eq? (car e) 'quote) #t]
          [else (and (memq (car e) pure) (for-all static? (cdr e)))]))
  (define (emit e)
    (cond [(eq? e 'x) 'x]
          [(static? e) (list 'lift e)]
          [(eq? (car e) 'walk)
           (unless (and (= (length e) 2) (static? (cadr e)))
             (rec-reject "walk needs static configuration" e))
           e]
          [(and (eq? (car e) 'again) (not (static? (caddr e))))
           (rec-reject "entry configuration depends on future input" e)]
          [(and (eq? (car e) 'if) (static? (cadr e)))
           (list 'cond (list (cadr e) (emit (caddr e))) (list 'else (emit (cadddr e))))]
          [(or (memq (car e) '(if again)) (assq (car e) arities))
           (cons 'later (cons (car e) (map emit (cdr e))))]
          [else (rec-reject "unsupported interpreter form" e)]))
  (emit body))

;; Try both divisions of an ordinary two-argument recursive definition.
;; Legal dynamic calls either keep their list or take its next tail.
;; Ambiguity is a reason to decline, never to silently swap the inputs.
(define-record-type staged-reader (fields static-index body))
(define (infer-reader definition)
  (unless (and (list? definition) (= (length definition) 3)
               (eq? (car definition) 'define) (list? (cadr definition))
               (= 3 (length (cadr definition))) (for-all binder? (cadr definition))
               (= 3 (length (union (cadr definition)))))
    (rec-reject "expected a binary Scheme definition" definition))
  (let* ([head (cadr definition)] [proc (car head)] [args (cdr head)]
         [source (unstage (caddr definition))])
    (define (attempt index)
      (define static (list-ref args index))
      (define dynamic (list-ref args (- 1 index)))
      (define (rename e)
        (cond [(eq? e static) 's] [(eq? e dynamic) 'x]
              [(or (number? e) (boolean? e)) (list 'quote e)]
              [(not (pair? e)) (rec-reject "unexpected free variable" e)]
              [(eq? (car e) 'quote) e]
              [(eq? (car e) proc)
               (unless (= 3 (length e)) (rec-reject "bad recursive arity" e))
               (let ([cfg (rename (list-ref (cdr e) index))]
                     [text (rename (list-ref (cdr e) (- 1 index)))])
                 (cond [(eq? text 'x) (list 'walk cfg)]
                       [(equal? text '(cdr x)) (list 'again text cfg)]
                       [else (rec-reject "not a list cursor" text)]))]
              [(or (eq? (car e) 'if) (assq (car e) arities))
               (cons (car e) (map rename (cdr e)))]
              [else (rec-reject "unknown operation" e)]))
      (guard (ex [(discovery-miss? ex) #f])
        (make-staged-reader index (infer-staging (rename source)))))
    (let ([answers (filter values (map attempt '(0 1)))])
      (unless (= 1 (length answers)) (rec-reject "no unique staging division" head))
      (car answers))))
