;; Propose a scalar counter for any relation machine. Follow a chain
;; of strictly increasing masks from the initial one. There can be at
;; most one more element than the number of bits. The host must verify
;; every transition and the readout before this proposal can be used.
(lambda (machine)
  (lambda (initial)
    (let ((ops (cdr machine))
          (goal (car machine))
          (image
            (rec join (rows)
              (lambda (set)
                (if (null? rows) 0
                    (let ((r (car rows)) (rest (join (cdr rows) set)))
                      (if (bit-member? set (car r)) (bits-or (cdr r) rest) rest))))))
          (subset (lambda (a) (lambda (b) (= (bits-or a b) b))))
          (grow
            (rec choose (xs)
              (lambda (state)
                (lambda (best)
                  (if (null? xs) best
                      (let ((y (image (cdr (car xs)) state)))
                        (choose (cdr xs) state
                          (if (= y state) best
                              (if (subset state y)
                                  (if (if best (subset y best) #t) y best)
                                  best)))))))))
          (chain
            ((rec visit (state)
               (let ((more (grow ops state #f)))
                 (cons state (if more (visit more) '())))) initial))
          (index
            (rec find (xs)
              (lambda (p)
                (if (null? xs) 0
                    (if (p (car xs)) 0 (+ 1 (find (cdr xs) p)))))))
          (strides
            (rec build (xs)
              (if (null? xs) '()
                  (let ((y (image (cdr (car xs)) initial)))
                    (cons (cons (car (car xs)) (index chain (lambda (x) (= x y))))
                          (build (cdr xs))))))))
      (cons chain (cons (index chain (lambda (x) (if (= (bits-or x goal) (+ x goal)) #f #t)))
                        (strides ops))))))
