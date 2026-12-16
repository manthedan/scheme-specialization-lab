;; Interpret a sparse polynomial on a dynamic tuple x. A sum is a list
;; of monomials (coefficient index ...). An index is a unary list, so
;; looking up a coordinate only needs static list operations.
(cond
  [(null? s) (lift '0)]
  [(eq? (car s) 'drop)
   (cond [(null? (cdr s)) x]
         [else (later cdr (walk (cons 'drop (cddr s))))])]
  [(number? (car s))
   (cond [(null? (cdr s)) (lift (car s))]
         [else (later * (later car (walk (cons 'drop (cadr s))))
                        (walk (cons (car s) (cddr s))))])]
  [(null? (cdr s)) (walk (car s))]
  [else (later + (walk (car s)) (walk (cdr s)))])
