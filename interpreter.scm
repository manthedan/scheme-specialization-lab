;; The object language has numbers, variables, binary operations, if,
;; and calls to captured unary closures. s = (expression . environment).
;; The top binding of each saved closure names its argument.
(cond
  [(number? (car s)) (lift (car s))]
  [(symbol? (car s))
   (cond
     [(eq? (cdr (assq (car s) (cdr s))) 'input) x]
     [(number? (cdr (assq (car s) (cdr s)))) (lift (cdr (assq (car s) (cdr s))))]
     ;; A delayed argument carries its caller's environment.
     [else (walk (cdr (assq (car s) (cdr s))))])]

  [(eq? (caar s) '+)
   (later + (walk (cons (cadar s) (cdr s))) (walk (cons (caddar s) (cdr s))))]
  [(eq? (caar s) '*)
   (later * (walk (cons (cadar s) (cdr s))) (walk (cons (caddar s) (cdr s))))]
  [(eq? (caar s) '-)
   (later - (walk (cons (cadar s) (cdr s))) (walk (cons (caddar s) (cdr s))))]
  [(eq? (caar s) '<)
   (later < (walk (cons (cadar s) (cdr s))) (walk (cons (caddar s) (cdr s))))]
  [(eq? (caar s) 'if)
   (later if (walk (cons (cadar s) (cdr s)))
             (walk (cons (caddar s) (cdr s)))
             (walk (cons (caddr (cdar s)) (cdr s))))]

  ;; A call becomes an internal frame ((closure) argument . caller-env).
  ;; Rebind only the formal. All free variables keep their home environment.
  [(pair? (caar s))
   (walk (cons (car (caar s))
               (cons (cons (caadr (caar s)) (cdr s)) (cddr (caar s)))))]
  [else
   (walk (cons (cons (cdr (assq (caar s) (cdr s))) '())
               (cons (cadar s) (cdr s))))])
