;; Reference semantics for the aggregate surface. Lower to ordinary
;; call-by-value Lisp. In particular, map really builds an intermediate list.
(define (batch-source expr)
  (define (reduce-list op xs)
    (let ([loop (gensym "fold")] [s (gensym "tail")])
      `((rec ,loop (,s)
          (if (null? ,s) 0
              (+ ,(if (eq? op 'sum) `(car ,s) 1) (,loop (cdr ,s)))))
        ,xs)))
  (define (lower e)
    (if (not (pair? e)) e
        (case (car e)
          [(let) `(let ,(map (lambda (b) (list (car b) (lower (cadr b)))) (cadr e))
                    ,(lower (caddr e)))]
          [(square) (let ([v (gensym "value")])
                      `(let ((,v ,(lower (cadr e)))) (* ,v ,v)))]
          [(sum length) (reduce-list (car e) (lower (cadr e)))]
          [(mean) (let ([s (gensym "values")])
                    `(let ((,s ,(lower (cadr e))))
                       (/ ,(reduce-list 'sum s) ,(reduce-list 'length s))))]
          [(map map-indexed)
           (let* ([f (cadr e)] [args (cadr f)] [loop (gensym "map")]
                  [p (gensym "cursor")] [s (gensym "tail")] [i (gensym "index")]
                  [v (list (car (last-pair args)) `(car ,s))]
                  [bs (if (eq? (car e) 'map) (list v) (list (list (car args) i) v))])
             `((rec ,loop (,p)
                 (let ((,i (car ,p)) (,s (cdr ,p)))
                   (if (null? ,s) '()
                       (cons (let ,bs ,(lower (caddr f)))
                             (,loop (cons (+ ,i 1) (cdr ,s)))))))
               (cons 0 ,(lower (caddr e)))))]
          [else (map lower e)])))
  `(lambda (xs) ,(lower expr)))
