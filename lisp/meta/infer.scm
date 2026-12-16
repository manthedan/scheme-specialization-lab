;; A small abstract interpreter, running on the guest machine. Its
;; input is the ordinary sequential let bindings in a specialized loop.
;; Abstract a bit test by its index. Abstract a set expression by
;; (contains-identity . contribution-tree). Joining two sets preserves
;; every contribution. A leaf (i . mask) contributes mask when bit i
;; is present. Unknown operations, including intersection, get no proof.
(lambda (arg)
  (lambda (bindings)
    (lambda (result)
      (let ((id (cons #t '()))
            (zero (cons #f '()))
            (get (lambda (env)
                   (lambda (name)
                     (if (symbol? name) (hash-get env name #f)
                         (if (= name 0) zero #f))))))
        ((rec visit (xs)
           (lambda (env)
             (if (null? xs) (get env result)
                 (let ((name (car (car xs))) (e (car (cdr (car xs))))
                       (op (car e)) (a (car (cdr e))) (b (car (cdr (cdr e))))
                       (v
                        (if (eq? op 'bit-member?)
                            (if (eq? a arg) b #f)
                            (if (eq? op 'if)
                                (let ((i (get env a)))
                                  (if (number? i)
                                      (if (= 0 (car (cdr (cdr (cdr e)))))
                                          (cons #f (cons i b)) #f)
                                      #f))
                                (if (eq? op 'bits-or)
                                    (let ((l (get env a)) (r (get env b)))
                                      (if (pair? l)
                                          (if (pair? r)
                                              (cons (if (car l) #t (car r))
                                                    (cons (cdr l) (cdr r))) #f)
                                          #f))
                                    #f)))))
                   (if v (visit (cdr xs) (hash-put env name v)) #f)))))
         bindings (hash-put (empty-hash) arg id))))))
