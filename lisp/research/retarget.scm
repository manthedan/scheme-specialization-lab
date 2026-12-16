;; Try to express a new observation as a union of existing predicates.
;; Return the new decoder or #f when no such union exists.
(lambda (facts)
  (lambda (goal)
    ((rec gather (xs)
       (lambda (bit)
         (lambda (code)
           (lambda (covered)
             (if (null? xs) (if (= covered goal) code #f)
                 (let ((m (car (car xs))))
                   (if (= (bits-or m goal) goal)
                       (gather (cdr xs) (* 2 bit) (+ code bit) (bits-or covered m))
                       (gather (cdr xs) (* 2 bit) code covered))))))))
     facts 1 0 0)))
