;; A second pass on the *output* of discovery. Each embedding row is an
;; atom's signature across the retained tests. Find union generators of
;; these rows, reusing the same decoder search as for new observations.
;; Inputs are just the learned machine and its table of input signatures.
(lambda (resolve)
  (lambda (machine)
    (lambda (embedding)
      (let ((collect
             (rec visit (rows)
               (lambda (basis)
                 (if (null? rows) basis
                     (let ((m (cdr (car rows))))
                       (visit (cdr rows)
                              (if (resolve basis m) basis (cons (cons m '()) basis))))))))
            (except
             (rec remove (xs)
               (lambda (m)
                 (if (null? xs) '()
                     (if (= m (car (car xs))) (cdr xs)
                         (cons (car xs) (remove (cdr xs) m)))))))
            ;; An early generator can become redundant after later rows.
            (all (collect embedding '()))
            (basis
             ((rec retire (xs)
                (lambda (out)
                  (if (null? xs) out
                      (let ((m (car (car xs))))
                        (retire (cdr xs) (if (resolve (except all m) m) out
                                            (cons (car xs) out))))))) all '()))
            (encode (lambda (mask)
                      (let ((code (resolve basis mask)))
                        (if code code (fail 'missing-generator)))))
            (inputs
             (rec pack (rows)
               (if (null? rows) '()
                   (let ((r (car rows)))
                     (cons (cons (car r) (encode (cdr r))) (pack (cdr rows)))))))
            (image
             (rec join (rows)
               (lambda (mask)
                 (if (null? rows) 0
                     (let ((r (car rows)) (rest (join (cdr rows) mask)))
                       (if (bit-member? mask (car r)) (bits-or (cdr r) rest) rest))))))
            (tabulate
             (lambda (f)
               (rec rows (xs)
                 (lambda (i)
                   (if (null? xs) '()
                       (cons (cons i (f (car (car xs)))) (rows (cdr xs) (+ 1 i))))))))
            (decoder ((tabulate (lambda (s) s)) basis 0))
            (build
             (rec ops (xs)
               (if (null? xs) '()
                   (let ((op (car xs))
                         (step (lambda (s) (encode (image (cdr op) s)))))
                     (cons (cons (car op) ((tabulate step) basis 0)) (ops (cdr xs)))))))
            (goal (car machine))
            (observe
             (rec test (xs)
               (if (null? xs) 0
                   (let ((m (car (car xs))))
                     (+ (if (= (bits-or m goal) (+ m goal)) 0 1) (* 2 (test (cdr xs)))))))))
        (cons decoder (cons (inputs embedding) (cons (observe basis) (build (cdr machine)))))))))
