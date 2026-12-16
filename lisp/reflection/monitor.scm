;; Static stream specification, dynamic list of exact numeric readings.
;; Root forms are (always p) and (eventually p). A predicate can use
;; <, =, and, or on the current reading and numeric constants.
(cond
  [(eq? s 'reading) (later car x)]
  [(number? s) (lift s)]
  [(eq? (car s) 'always)
   (later if (later null? x) (lift '#t)
             (later if (walk (cadr s)) (loop (later cdr x)) (lift '#f)))]
  [(eq? (car s) 'eventually)
   (later if (later null? x) (lift '#f)
             (later if (walk (cadr s)) (lift '#t) (loop (later cdr x))))]
  [(eq? (car s) '<) (later < (walk (cadr s)) (walk (caddr s)))]
  [(eq? (car s) '=) (later = (walk (cadr s)) (walk (caddr s)))]
  [(eq? (car s) 'and) (later if (walk (cadr s)) (walk (caddr s)) (lift '#f))]
  [(eq? (car s) 'or) (later if (walk (cadr s)) (lift '#t) (walk (caddr s)))]
  [else (later fail (lift s))])
