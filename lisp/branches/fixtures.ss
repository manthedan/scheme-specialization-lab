;; Scale up examples/shift-window.scm. The output is ordinary Scheme.
;; Only the source, with no width or other annotations, goes to discover.
(define (window-source width)
  (unless (and (fixnum? width) (even? width) (<= 2 width 94))
    (error 'window-source "expected even width from 2 to 94" width))
  (let* ([names (map (lambda (i) (string->symbol (format "bucket~a" i))) (iota width))]
         [last (car (last-pair names))]
         [rest (list-head names (- width 1))])
    `(begin
       (define (search xs ,@names)
         (if (null? xs)
             (positive? ,(fold-right term+ 0 (list-head names (quotient width 2))))
             (let ((x (car xs)) (tail (cdr xs)))
               (if (= x 2)
                   (search tail ,(cadr names) ,(car names) ,@(cddr names))
                   (if (= x 0)
                       (search tail ,last ,@rest)
                       (or (search tail ,last ,@rest)
                           (search tail (+ ,last x) ,@rest)))))))
       (define (can-land? xs) (search xs ,@(make-list width 0))))))

;; Every item must be assigned to exactly one accumulator.
(define (allocation-source width)
  (unless (and (fixnum? width) (<= 2 width 80)) (error 'allocation-source "expected 2 to 80 arguments"))
  (let ([names (map (lambda (i) (string->symbol (format "box~a" i))) (iota width))])
    `(begin
       (define (assign xs ,@names)
         (if (null? xs)
             (and ,@(map (lambda (x) (list 'positive? x)) names))
             (let ((item (car xs)) (rest (cdr xs)))
               (or ,@(map (lambda (chosen)
                            `(assign rest ,@(map (lambda (x) (if (eq? x chosen) (list '+ x 'item) x))
                                                names))) names)))))
       (define (full? xs) (assign xs ,@(make-list width 0))))))
