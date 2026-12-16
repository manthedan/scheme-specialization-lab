#(refinement
  ((choose
     (xs missing)
     (if (= missing 0)
         0
         (if (null? xs)
             1152921504606846976
             (min (choose (cdr (cdr xs)) missing)
                  (+ (car xs)
                     (choose
                       (cdr (cdr xs))
                       (bits-and missing (car (cdr xs)))))))))
    (solve (xs) (choose (cdr xs) (car xs))))
  ((dependencies ((0 1) (0)))
    (probes 30)
    (jobs
      (((function 0) (sites (1 2)) (repeated 37) (constant ()) (guard (0 1))
         (key (0 1))
         (refutations
           ((() (3 ((3 2) 1152921504606846976) ((3 0) 0)) (1) answer)
             ((1) (9 ((3 4) 1) ((5 4) 1152921504606846976))
                  (0)
                  answer)))))))
  (lambda (input)
    (let ([data (list->array input)]
          [size (array-length data)]
          [radix 1000003]
          [f0 (rec f0
                (a0)
                (lambda (a1)
                  (lambda (cache)
                    (lambda (memo)
                      (let ([compute (lambda (ignored)
                                       (if (= a1 0)
                                           (cons 0 memo)
                                           (if (= a0 size)
                                               (cons
                                                 1152921504606846976
                                                 memo)
                                               (let ([tmp1 (f0 (+ (+ a0 1)
                                                                  1)
                                                               a1
                                                               #t
                                                               memo)]
                                                     [memo (cdr tmp1)])
                                                 (let ([tmp2 (f0 (+ (+ a0
                                                                       1)
                                                                    1)
                                                                 (bits-and
                                                                   a1
                                                                   (array-ref
                                                                     data
                                                                     (+ a0
                                                                        1)))
                                                                 #t
                                                                 memo)]
                                                       [memo (cdr tmp2)])
                                                   (cons
                                                     (min (car tmp1)
                                                          (+ (array-ref
                                                               data
                                                               a0)
                                                             (car tmp2)))
                                                     memo))))))])
                        (if cache
                            (let ([key (+ 0 (* 2 (+ (* a0 radix) a1)))]
                                  [saved (hash-get memo key #f)])
                              (if (if saved
                                      (if (= 0 (car saved))
                                          (if (= a0 (car (cdr saved)))
                                              (if (= a1
                                                     (car (cdr (cdr saved))))
                                                  #t
                                                  #f)
                                              #f)
                                          #f)
                                      #f)
                                  (cons (cdr (cdr (cdr saved))) memo)
                                  (let ([out (compute 0)])
                                    (cons
                                      (car out)
                                      (hash-put
                                        (cdr out)
                                        key
                                        (cons
                                          0
                                          (cons
                                            a0
                                            (cons a1 (car out)))))))))
                            (compute 0)))))))]
          [f1 (rec f1
                (a0)
                (lambda (memo)
                  (let ([tmp3 (f0 (+ a0 1) (array-ref data a0) #f memo)]
                        [memo (cdr tmp3)])
                    (cons (car tmp3) memo))))])
      (car (f1 0 (empty-hash))))))
