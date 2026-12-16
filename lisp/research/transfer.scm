;; Static s is (dispatch (op (source . targets) ...) ...).
;; Dynamic x is (op . possible-sources). The join is bitwise union.
;; Ordinary execution and mix both consume this same interpreter.
(cond
  [(eq? (car s) 'dispatch)
   (cond
     [(null? (cdr s)) (later fail (later car x))]
     [else
      (later if (later eq? (later car x) (lift (caadr s)))
             (walk (cons 'rows (cdr (cadr s))))
             (walk (cons 'dispatch (cddr s))))])]
  [(null? (cdr s)) (lift '0)]
  [else
   (later bits-or
          (later if (later bit-member? (later cdr x) (lift (caadr s)))
                 (lift (cdr (cadr s))) (lift '0))
          (walk (cons 'rows (cddr s))))])
