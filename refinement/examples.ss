;; A family with real redundant histories. Each lane changes in
;; lockstep, so a trace can separate returns with just one lane.
(define (rf-wide n)
  (let ([xs (map (lambda (i) (rf-name 'lane i)) (iota n))])
    `(begin
       (define (visit items ,@xs)
         (if (null? items) ,(fold-right (lambda (x e) (list '+ x e)) 0 xs)
             (min (visit (cdr items) ,@xs)
                  (visit (cdr items) ,@(map (lambda (x) (list '+ x 1)) xs)))))
       (define (value items) (visit items ,@(make-list n 0))))))
(define rf-noise
  '(begin
     (define (walk xs score log)
       (if (null? xs) (* score score)
           (+ (walk (cdr xs) score (* log 2))
              (walk (cdr xs) (+ score 1) (+ 1 (* log 2))))))
     (define (sum xs) (walk xs 0 0))))
;; The probe alphabet never contains 99. An answer-only projection
;; misses this distinction. Reuse must remain conditional.
(define rf-hidden
  '(begin
     (define (walk xs a b)
       (if (null? xs) (+ a b)
           (+ (walk (cdr xs) a b)
              (walk (cdr xs) (+ a 1) (+ b (if (= (car xs) 99) 2 1))))))
     (define (total xs) (walk xs 0 0))))
