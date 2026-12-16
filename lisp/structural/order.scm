;; Interpreter for order expressions. Static syntax s, dynamic pair x.
;; The proof checker and the generated stack use the same predicate.
(cond
  [(eq? s 'wanted) (later car x)]
  [(eq? s 'value) (later cdr x)]
  [(pair? s)
   (cond
     [(eq? (car s) '<) (later < (walk (cadr s)) (walk (caddr s)))]
     [(eq? (car s) '=) (later = (walk (cadr s)) (walk (caddr s)))]
     [else (later if (walk (cadr s)) (walk (caddr s)) (walk (caddr (cdr s))))])]
  [else (lift s)])
