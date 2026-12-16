;; Meter completed primitive applications on the existing CEK machine.
;; Partial applications don't count. The second result counts transitions.
(define (measure state world op)
  (define (completing? s)
    (and (eq? (car s) 'return) (pair? (caddr s))
         (let ([frame (caaddr s)])
           (and (eq? 'argument (car frame))
                (let ([f (cadr frame)])
                  (and (vector? f) (eq? 'builtin (vector-ref f 0))
                       (eq? op (vector-ref f 1))
                       (= (arity op) (+ 1 (length (vector-ref f 2))))))))))
  (let loop ([s state] [steps 0] [calls 0])
    (case (car s)
      [(done) (list (cadr s) steps calls)]
      [(need) (loop (answer s (world (cadr s) (caddr s))) steps calls)]
      [else (loop (step s) (+ steps 1) (if (completing? s) (+ calls 1) calls))])))
