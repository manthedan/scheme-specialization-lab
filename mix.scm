;; The entire specializer. Its source is also a legal input to itself.
;; s = syntax being specialized, x = value of the program's static argument.
;; walk descends into syntax. loop restarts at the root with a new value.
(cond
  [(eq? s 's) x]
  [(eq? s 'x) (lift 'x)]
  [(eq? (car s) 'quote) (lift (cadr s))]

  ;; The inner program takes a step on known data. In a compiler for
  ;; that program, this very step becomes a recursive call.
  [(eq? (car s) 'walk) (loop (walk (cadr s)))]
  [(eq? (car s) 'cond)
   (cond
     [(eq? (caadr s) 'else) (walk (cadadr s))]
     [else (later if (walk (caadr s))
                     (walk (cadadr s))
                     (walk (cons 'cond (cddr s))))])]

  ;; These forms describe the code that will survive.
  [(eq? (car s) 'lift) (later list (lift 'quote) (walk (cadr s)))]
  [(eq? (car s) 'loop) (later list (lift 'loop) (walk (cadr s)))]
  [(eq? (car s) 'later)
   (later cons (lift (cadr s)) (walk (cons 'args (cddr s))))]
  [(eq? (car s) 'args)
   (cond
     [(null? (cdr s)) (lift '())]
     [else (later cons (walk (cadr s)) (walk (cons 'args (cddr s))))])]

  ;; Static primitives. Each must also be available one stage later.
  [(eq? (car s) 'eq?)     (later eq?     (walk (cadr s)) (walk (caddr s)))]
  [(eq? (car s) 'cons)    (later cons    (walk (cadr s)) (walk (caddr s)))]
  [(eq? (car s) 'assq)    (later assq    (walk (cadr s)) (walk (caddr s)))]
  [(eq? (car s) 'number?) (later number? (walk (cadr s)))]
  [(eq? (car s) 'symbol?) (later symbol? (walk (cadr s)))]
  [(eq? (car s) 'pair?)   (later pair?   (walk (cadr s)))]
  [(eq? (car s) 'null?)   (later null?   (walk (cadr s)))]
  [(eq? (car s) 'car)     (later car     (walk (cadr s)))]
  [(eq? (car s) 'cdr)     (later cdr     (walk (cadr s)))]
  [(eq? (car s) 'caar)    (later caar    (walk (cadr s)))]
  [(eq? (car s) 'cadr)    (later cadr    (walk (cadr s)))]
  [(eq? (car s) 'cdar)    (later cdar    (walk (cadr s)))]
  [(eq? (car s) 'cddr)    (later cddr    (walk (cadr s)))]
  [(eq? (car s) 'caadr)   (later caadr   (walk (cadr s)))]
  [(eq? (car s) 'cadar)   (later cadar   (walk (cadr s)))]
  [(eq? (car s) 'caddr)   (later caddr   (walk (cadr s)))]
  [(eq? (car s) 'cadadr)  (later cadadr  (walk (cadr s)))]
  [(eq? (car s) 'caddar)  (later caddar  (walk (cadr s)))]
  [else (later error (lift 'mix) (lift '"unknown static form") (lift s))])
