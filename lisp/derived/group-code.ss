;; A record is (key . (since . summary)). Lazy reduction: settle an
;; unchanged group only when it changes or when the input ends. A row
;; entering at i contributes a(h)*(j-i)+b(h) at inclusive endpoint j.
(define (group-unit mode)
  (case mode [(count) 1] [(moments) '(cons 1 t)] [(constant) 0]
        [(bounds) '(cons t t)] [else 't]))
(define (group-union mode)
  (case mode [(count) '(+ pending data)] [(constant) 0]
        [(moments) '(cons (+ (car pending) (car data)) (+ (cdr pending) (cdr data)))]
        [(bounds) '(cons (min (car pending) (car data)) (max (cdr pending) (cdr data)))]
        [(earliest) '(min pending data)] [(latest) '(max pending data)]))
(define (group-settle mode op a b)
  (define (at age) (term+ (term* a age) b))
  (define contribution
    (case mode
      [(count) (term* '(- t since) (term* 'data b))]
      [(moments)
       (let ([mean '(* 1/2 (+ since (- t 1)))])
         (term* '(- t since)
                (term+ (term* a `(- (* (car data) ,mean) (cdr data))) (term* b '(car data)))))]
      [(constant) b]
      [(earliest) (at '(- (- t 1) data))]
      [(latest) (at '(- since data))]
      [(bounds) (list op (at '(- since (cdr data))) (at '(- (- t 1) (car data))))]))
  (list op 'best contribution))

;; Interpret the synthesized list syntax as guest expressions. Recursive
;; results carry the reduction as well as the new collection. Keeping
;; a record leaves its time interval open. A join closes the old one.
(define (group-program proof layout)
  (define (field k) (cadr (assq k proof)))
  (define mode (field 'summary))
  (define settle (apply group-settle mode (field 'reward)))
  (define rules (caddr layout))
  (define (record data) `(cons key (cons t ,data)))
  (define unpack '((h (car head)) (since (car (cdr head))) (data (cdr (cdr head)))))
  (define (lower e acc)
    (define (value x)
      (case x [(old) 'head] [(new) (record 'pending)] [(both) (record (group-union mode))]))
    (cond [(symbol? e)
           `(cons ,acc ,(case e [(rows) 'rows] [(tail) '(cdr rows)] [(nil) ''()]))]
          [(eq? (car e) 'recur)
           `(edit (cdr rows) ,(if (eq? (cadr e) 'both) (group-union mode) 'pending) ,acc)]
          [else
           (let ([r (lower (caddr e) acc)] [v (value (cadr e))])
             (if (eq? (car r) 'cons) `(cons ,(cadr r) (cons ,v ,(caddr r)))
                 `(let ((result ,r)) (cons (car result) (cons ,v (cdr result))))))]))
  (define (body cmp)
    (let ([e (cdr (assq cmp rules))])
      (lower e (if (memq 'both (flatten-layout e)) settle 'best))))
  (define (flatten-layout e)
    (if (pair? e) (apply append (map flatten-layout e)) (list e)))
  (define edit
    `(rec edit (rows) (lambda (pending) (lambda (best)
       (if (null? rows) ,(body 'empty)
           (let ((head (car rows)) ,@unpack)
             (if (< h key) ,(body '<) (if (= h key) ,(body '=) ,(body '>)))))))))
  `(lambda (input)
     ((rec scan (xs) (lambda (t) (lambda (rows) (lambda (best)
        (if (null? xs)
            ((rec finish (ys) (lambda (best)
               (if (null? ys) best
                   (let ((head (car ys)) ,@unpack) (finish (cdr ys) ,settle))))) rows best)
            (let ((item (car xs)) (key ,(field 'initial))
                  (next (,edit rows ,(group-unit mode) best)))
              (scan (cdr xs) (+ t 1) (cdr next) (car next))))))))
      input 0 '() 0)))
