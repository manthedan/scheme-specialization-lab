;; Translate a saved signature when the concrete states have been lost.
;; Both encodings use the same atom numbering. A certificate of ambiguity
;; consists of two possible pasts and a future word that separates them.
(lambda (embedding)
  (lambda (new-facts)
    (lambda (saved)
      (let ((join
             (rec gather (rows)
               (lambda (set)
                 (if (null? rows) 0
                     (let ((r (car rows)) (rest (gather (cdr rows) set)))
                       (if (bit-member? set (car r)) (bits-or rest (cdr r)) rest))))))
            (disjoint (lambda (a) (lambda (b) (= (bits-or a b) (+ a b)))))
            ;; Largest compatible set that avoids the specified atoms.
            (allowed
             (rec collect (rows)
               (lambda (avoid)
                 (if (null? rows) 0
                     (let ((r (car rows)) (tail (* 2 (collect (cdr rows) avoid))))
                       (if (bit-member? avoid (car r)) tail
                           (if (= (bits-or saved (cdr r)) saved) (+ 1 tail) tail)))))))
            (all (allowed embedding 0))
            ;; Drop redundant members without changing either observation.
            (shrink
             (rec trim (rows)
               (lambda (bit)
                 (lambda (set)
                   (lambda (target)
                     (if (null? rows) set
                         (let ((next (lambda (s) (trim (cdr rows) (* 2 bit) s target))))
                           (if (bit-member? set (car (car rows)))
                               (let ((less (- set bit)))
                                 (if (if (= (join embedding less) saved)
                                         (eq? (disjoint less target) (disjoint set target)) #f)
                                     (next less) (next set)))
                               (next set)))))))))
            (convert
             (rec visit (facts)
               (lambda (bit)
                 (lambda (code)
                   (if (null? facts) (list 'ok code)
                       (let ((f (car facts)) (target (car f)))
                         (if (disjoint all target) (visit (cdr facts) (* 2 bit) code)
                             (let ((without (allowed embedding target)))
                               (if (= (join embedding without) saved)
                                   (list 'ambiguous (shrink embedding 1 without target)
                                         (shrink embedding 1 all target) (cdr f))
                                   (visit (cdr facts) (* 2 bit) (+ code bit))))))))))))
        (if (= (join embedding all) saved)
            (convert new-facts 1 0)
            (fail 'unreachable-signature))))))
