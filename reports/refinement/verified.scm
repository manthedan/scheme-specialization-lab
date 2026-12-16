(0 declined "outside pure scalar grammar")
(1 accepted
   #(refinement
     ((drop
        (xs balance)
        (if (null? xs)
            0
            (let ([#{tmp refinement-0} (+ balance (car xs))]
                  [#{tmp refinement-1} (+ 1 (drop (cdr xs) balance))]
                  [next #{tmp refinement-0}]
                  [skip #{tmp refinement-1}])
              (if (< next 0) skip (min skip (drop (cdr xs) next))))))
       (cost (xs) (drop xs 0)))
     ((dependencies ((0 1) (0)))
       (probes 35)
       (jobs
         (((function 0) (sites (2 6)) (repeated 1313) (constant ()) (guard (0 1))
            (key (0 1))
            (refutations
              ((() (5 ((1 0) 1) ((2 0) 0)) (0) answer)
                ((0) (19 ((5 0) 2) ((5 2) 1)) (1) answer)))))))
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
                                          (if (= a0 size)
                                              (cons 0 memo)
                                              (let ([v1 (+ a1
                                                           (array-ref
                                                             data
                                                             a0))])
                                                (let ([tmp1 (f0 (+ a0 1)
                                                                a1
                                                                #t
                                                                memo)]
                                                      [memo (cdr tmp1)])
                                                  (let ([v3 (+ 1
                                                               (car tmp1))])
                                                    (let ([v4 v1])
                                                      (let ([v5 v3])
                                                        (if (< v4 0)
                                                            (cons v5 memo)
                                                            (let ([tmp2 (f0 (+ a0
                                                                               1)
                                                                            v4
                                                                            #t
                                                                            memo)]
                                                                  [memo (cdr tmp2)])
                                                              (cons
                                                                (min v5
                                                                     (car tmp2))
                                                                memo))))))))))])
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
                     (let ([tmp3 (f0 a0 0 #f memo)] [memo (cdr tmp3)])
                       (cons (car tmp3) memo))))])
         (car (f1 0 (empty-hash)))))))
(2 declined "outside pure scalar grammar")
(3 accepted
   #(refinement
     ((mass
        (xs n)
        (if (= n 0) 0 (+ (car xs) (mass (cdr xs) (- n 1)))))
       (drop (xs n) (if (= n 0) xs (drop (cdr xs) (- n 1))))
       (cost
         (xs n cut)
         (if (< n 2)
             0
             (if (= cut n)
                 1000000000
                 (min (+ (mass xs n)
                         (+ (cost xs cut 1)
                            (cost (drop xs cut) (- n cut) 1)))
                      (cost xs n (+ cut 1))))))
       (merge-all (xs) (cost xs (length xs) 1)))
     ((dependencies ((0 1) (0 1) (0 1 2) (0)))
       (probes 35)
       (jobs
         (((function 0) (sites (1 7)) (repeated 840) (constant ()) (guard (0 1))
            (key (0 1))
            (refutations
              ((() (1 ((0 3) 3) ((1 2) 2)) (0 1) answer)
                ((0) (1 ((0 3) 3) ((0 2) 2)) (1) answer)
                ((1) (2 ((1 2) 3) ((0 2) 1)) (0) answer))))
           ((function 1) (sites (3 8)) (repeated 840) (constant ()) (guard (0 1))
             (key (0 1))
             (refutations
               ((() (0 ((0 1) 1) ((1 1) 2)) (0) answer)
                 ((0) (0 ((1 0) 1) ((1 1) 2)) (1) answer))))
           ((function 2) (sites (2 4)) (repeated 1015) (constant (2)) (guard (0 1))
             (key (0 1))
             (refutations
               ((() (1 ((0 1 1) 0) ((1 2 1) 2)) (0 1) answer)
                 ((0) (1 ((1 2 1) 2) ((1 1 1) 0)) (1) answer)
                 ((1) (2 ((1 2 1) 3) ((0 2 1) 1)) (0) answer)))))))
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
                                              (let ([tmp7 (f0 (+ a0 1)
                                                              (- a1 1)
                                                              #t
                                                              memo)]
                                                    [memo (cdr tmp7)])
                                                (cons
                                                  (+ (array-ref data a0)
                                                     (car tmp7))
                                                  memo))))])
                           (if cache
                               (let ([key (+ 0 (* 4 (+ (* a0 radix) a1)))]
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
                   (lambda (a1)
                     (lambda (cache)
                       (lambda (memo)
                         (let ([compute (lambda (ignored)
                                          (if (= a1 0)
                                              (cons a0 memo)
                                              (let ([tmp8 (f1 (+ a0 1)
                                                              (- a1 1)
                                                              #t
                                                              memo)]
                                                    [memo (cdr tmp8)])
                                                (cons (car tmp8) memo))))])
                           (if cache
                               (let ([key (+ 1 (* 4 (+ (* a0 radix) a1)))]
                                     [saved (hash-get memo key #f)])
                                 (if (if saved
                                         (if (= 1 (car saved))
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
                                             1
                                             (cons
                                               a0
                                               (cons a1 (car out)))))))))
                               (compute 0)))))))]
             [f2 (rec f2
                   (a0)
                   (lambda (a1)
                     (lambda (a2)
                       (lambda (cache)
                         (lambda (memo)
                           (let ([compute (lambda (ignored)
                                            (if (< a1 2)
                                                (cons 0 memo)
                                                (if (= a2 a1)
                                                    (cons 1000000000 memo)
                                                    (let ([tmp1 (f0 a0
                                                                    a1
                                                                    #t
                                                                    memo)]
                                                          [memo (cdr tmp1)])
                                                      (let ([tmp2 (f2 a0 a2 1
                                                                      #t
                                                                      memo)]
                                                            [memo (cdr tmp2)])
                                                        (let ([tmp4 (f1 a0
                                                                        a2
                                                                        #t
                                                                        memo)]
                                                              [memo (cdr tmp4)])
                                                          (let ([tmp3 (f2 (car tmp4)
                                                                          (- a1
                                                                             a2)
                                                                          1
                                                                          #t
                                                                          memo)]
                                                                [memo (cdr tmp3)])
                                                            (let ([tmp5 (f2 a0
                                                                            a1
                                                                            (+ a2
                                                                               1)
                                                                            #f
                                                                            memo)]
                                                                  [memo (cdr tmp5)])
                                                              (cons
                                                                (min (+ (car tmp1)
                                                                        (+ (car tmp2)
                                                                           (car tmp3)))
                                                                     (car tmp5))
                                                                memo)))))))))])
                             (if cache
                                 (let ([key (+ 2
                                               (* 4 (+ (* a0 radix) a1)))]
                                       [saved (hash-get memo key #f)])
                                   (if (if saved
                                           (if (= 2 (car saved))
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
                                               2
                                               (cons
                                                 a0
                                                 (cons a1 (car out)))))))))
                                 (compute 0))))))))]
             [f3 (rec f3
                   (a0)
                   (lambda (memo)
                     (let ([tmp6 (f2 a0 (- size a0) 1 #f memo)]
                           [memo (cdr tmp6)])
                       (cons (car tmp6) memo))))])
         (car (f3 0 (empty-hash)))))))
(4 accepted
   #(refinement
     ((at (xs i) (if (= i 0) (car xs) (at (cdr xs) (- i 1))))
       (drop (xs n) (if (= n 0) xs (drop (cdr xs) (- n 1))))
       (best
         (xs n left right i)
         (if (= i n)
             0
             (let ([x (at xs i)])
               (max (best xs n left right (+ i 1))
                    (+ (* left (* x right))
                       (+ (best xs i left x 0)
                          (best (drop xs (+ i 1)) (- n (+ i 1)) x right
                            0)))))))
       (burst (xs) (best xs (length xs) 1 1 0)))
     ((dependencies ((0 1) (0 1) (0 1 2 3 4) (0)))
       (probes 35)
       (jobs
         (((function 0) (sites (1 8)) (repeated 1085) (constant ()) (guard (0 1))
            (key (0 1))
            (refutations
              ((() (2 ((0 0) 0) ((0 1) 1)) (1) answer)
                ((1) (2 ((0 0) 0) ((1 0) 1)) (0) answer))))
           ((function 1) (sites (5 9)) (repeated 1085) (constant ()) (guard (0 1))
             (key (0 1))
             (refutations
               ((() (0 ((0 1) 1) ((0 2) 2)) (1) answer)
                 ((1) (0 ((0 1) 1) ((1 1) 2)) (0) answer))))
           ((function 2) (sites (4 6)) (repeated 1295) (constant (4))
             (guard (0 1 2 3)) (key (0 1))
             (refutations
               ((() (1 ((0 2 1 1 0) 2) ((0 1 1 1 0) 1)) (1) answer)
                 ((1) (2 ((0 1 1 1 0) 0) ((2 1 1 1 0) 2)) (0) answer)))))))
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
                                              (cons
                                                (array-ref data a0)
                                                memo)
                                              (let ([tmp7 (f0 (+ a0 1)
                                                              (- a1 1)
                                                              #t
                                                              memo)]
                                                    [memo (cdr tmp7)])
                                                (cons (car tmp7) memo))))])
                           (if cache
                               (let ([key (+ 0 (* 4 (+ (* a0 radix) a1)))]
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
                   (lambda (a1)
                     (lambda (cache)
                       (lambda (memo)
                         (let ([compute (lambda (ignored)
                                          (if (= a1 0)
                                              (cons a0 memo)
                                              (let ([tmp8 (f1 (+ a0 1)
                                                              (- a1 1)
                                                              #t
                                                              memo)]
                                                    [memo (cdr tmp8)])
                                                (cons (car tmp8) memo))))])
                           (if cache
                               (let ([key (+ 1 (* 4 (+ (* a0 radix) a1)))]
                                     [saved (hash-get memo key #f)])
                                 (if (if saved
                                         (if (= 1 (car saved))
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
                                             1
                                             (cons
                                               a0
                                               (cons a1 (car out)))))))))
                               (compute 0)))))))]
             [f2 (rec f2
                   (a0)
                   (lambda (a1)
                     (lambda (a2)
                       (lambda (a3)
                         (lambda (a4)
                           (lambda (cache)
                             (lambda (memo)
                               (let ([compute (lambda (ignored)
                                                (if (= a4 a1)
                                                    (cons 0 memo)
                                                    (let ([tmp1 (f0 a0
                                                                    a4
                                                                    #t
                                                                    memo)]
                                                          [memo (cdr tmp1)])
                                                      (let ([v2 (car tmp1)])
                                                        (let ([tmp2 (f2 a0 a1
                                                                        a2
                                                                        a3
                                                                        (+ a4
                                                                           1)
                                                                        #f
                                                                        memo)]
                                                              [memo (cdr tmp2)])
                                                          (let ([tmp3 (f2 a0
                                                                          a4
                                                                          a2
                                                                          v2
                                                                          0
                                                                          #t
                                                                          memo)]
                                                                [memo (cdr tmp3)])
                                                            (let ([tmp5 (f1 a0
                                                                            (+ a4
                                                                               1)
                                                                            #t
                                                                            memo)]
                                                                  [memo (cdr tmp5)])
                                                              (let ([tmp4 (f2 (car tmp5)
                                                                              (- a1
                                                                                 (+ a4
                                                                                    1))
                                                                              v2
                                                                              a3
                                                                              0
                                                                              #t
                                                                              memo)]
                                                                    [memo (cdr tmp4)])
                                                                (cons
                                                                  (max (car tmp2)
                                                                       (+ (* a2
                                                                             (* v2
                                                                                a3))
                                                                          (+ (car tmp3)
                                                                             (car tmp4))))
                                                                  memo)))))))))])
                                 (if cache
                                     (let ([key (+ 2
                                                   (* 4
                                                      (+ (* a0 radix)
                                                         a1)))]
                                           [saved (hash-get memo key #f)])
                                       (if (if saved
                                               (if (= 2 (car saved))
                                                   (if (= a0
                                                          (car (cdr saved)))
                                                       (if (= a1
                                                              (car (cdr (cdr saved))))
                                                           (if (= a2
                                                                  (car (cdr (cdr (cdr saved)))))
                                                               (if (= a3
                                                                      (car (cdr (cdr (cdr (cdr saved))))))
                                                                   #t
                                                                   #f)
                                                               #f)
                                                           #f)
                                                       #f)
                                                   #f)
                                               #f)
                                           (cons
                                             (cdr (cdr (cdr (cdr (cdr saved)))))
                                             memo)
                                           (let ([out (compute 0)])
                                             (cons
                                               (car out)
                                               (hash-put
                                                 (cdr out)
                                                 key
                                                 (cons
                                                   2
                                                   (cons
                                                     a0
                                                     (cons
                                                       a1
                                                       (cons
                                                         a2
                                                         (cons
                                                           a3
                                                           (car out)))))))))))
                                     (compute 0))))))))))]
             [f3 (rec f3
                   (a0)
                   (lambda (memo)
                     (let ([tmp6 (f2 a0 (- size a0) 1 1 0 #f memo)]
                           [memo (cdr tmp6)])
                       (cons (car tmp6) memo))))])
         (car (f3 0 (empty-hash)))))))
(5 accepted
   #(refinement
     ((drop (xs n) (if (= n 0) xs (drop (cdr xs) (- n 1))))
       (pal (xs n)
            (if (< n 2)
                #t
                (if (= (car xs) (car (drop xs (- n 1))))
                    (pal (cdr xs) (- n 2))
                    #f)))
       (pieces
         (xs n)
         (if (null? xs)
             0
             (if (< (length xs) n)
                 1000000
                 (min (if (pal xs n) (+ 1 (pieces (drop xs n) 1)) 1000000)
                      (pieces xs (+ n 1))))))
       (best (xs) (pieces xs 1)))
     ((dependencies ((0 1) (0 1) (0 1) (0)))
       (probes 35)
       (jobs
         (((function 0) (sites (2 6 7)) (repeated 835) (constant ()) (guard (0 1))
            (key (0 1))
            (refutations
              ((() (0 ((0 1) 1) ((1 1) 2)) (0) answer)
                ((0) (0 ((1 0) 1) ((1 1) 2)) (1) answer))))
           ((function 1) (sites (1 8)) (repeated 264) (constant ()) (guard (0 1))
             (key (0 1))
             (refutations
               ((() (2 ((0 1) #t) ((1 2) #f)) (0 1) answer)
                 ((0) (2 ((1 1) #t) ((1 2) #f)) (1) answer)
                 ((1) (0 ((0 1) #t) ((1 1) #t)) (0) alias))))
           ((function 2) (sites (3)) (repeated 85) (constant (1)) (guard (0))
             (key (0))
             (refutations ((() (0 ((1 1) 1) ((3 1) 0)) (0) answer)))))))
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
                                              (cons a0 memo)
                                              (let ([tmp7 (f0 (+ a0 1)
                                                              (- a1 1)
                                                              #t
                                                              memo)]
                                                    [memo (cdr tmp7)])
                                                (cons (car tmp7) memo))))])
                           (if cache
                               (let ([key (+ 0 (* 4 (+ (* a0 radix) a1)))]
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
                   (lambda (a1)
                     (lambda (cache)
                       (lambda (memo)
                         (let ([compute (lambda (ignored)
                                          (if (< a1 2)
                                              (cons #t memo)
                                              (let ([tmp8 (f0 a0
                                                              (- a1 1)
                                                              #t
                                                              memo)]
                                                    [memo (cdr tmp8)])
                                                (if (= (array-ref data a0)
                                                       (array-ref
                                                         data
                                                         (car tmp8)))
                                                    (let ([tmp9 (f1 (+ a0
                                                                       1)
                                                                    (- a1
                                                                       2)
                                                                    #t
                                                                    memo)]
                                                          [memo (cdr tmp9)])
                                                      (cons
                                                        (car tmp9)
                                                        memo))
                                                    (cons #f memo)))))])
                           (if cache
                               (let ([key (+ 1 (* 4 (+ (* a0 radix) a1)))]
                                     [saved (hash-get memo key #f)])
                                 (if (if saved
                                         (if (= 1 (car saved))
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
                                             1
                                             (cons
                                               a0
                                               (cons a1 (car out)))))))))
                               (compute 0)))))))]
             [f2 (rec f2
                   (a0)
                   (lambda (a1)
                     (lambda (cache)
                       (lambda (memo)
                         (let ([compute (lambda (ignored)
                                          (if (= a0 size)
                                              (cons 0 memo)
                                              (if (< (- size a0) a1)
                                                  (cons 1000000 memo)
                                                  (let ([tmp1 (f1 a0
                                                                  a1
                                                                  #t
                                                                  memo)]
                                                        [memo (cdr tmp1)])
                                                    (let ([tmp2 (if (car tmp1)
                                                                    (let ([tmp4 (f0 a0
                                                                                    a1
                                                                                    #t
                                                                                    memo)]
                                                                          [memo (cdr tmp4)])
                                                                      (let ([tmp3 (f2 (car tmp4)
                                                                                      1
                                                                                      #t
                                                                                      memo)]
                                                                            [memo (cdr tmp3)])
                                                                        (cons
                                                                          (+ 1
                                                                             (car tmp3))
                                                                          memo)))
                                                                    (cons
                                                                      1000000
                                                                      memo))]
                                                          [memo (cdr tmp2)])
                                                      (let ([tmp5 (f2 a0
                                                                      (+ a1
                                                                         1)
                                                                      #f
                                                                      memo)]
                                                            [memo (cdr tmp5)])
                                                        (cons
                                                          (min (car tmp2)
                                                               (car tmp5))
                                                          memo)))))))])
                           (if cache
                               (let ([key (+ 2 (* 4 a0))]
                                     [saved (hash-get memo key #f)])
                                 (if (if saved
                                         (if (= 2 (car saved))
                                             (if (= a0 (car (cdr saved)))
                                                 #t
                                                 #f)
                                             #f)
                                         #f)
                                     (cons (cdr (cdr saved)) memo)
                                     (let ([out (compute 0)])
                                       (cons
                                         (car out)
                                         (hash-put
                                           (cdr out)
                                           key
                                           (cons
                                             2
                                             (cons a0 (car out))))))))
                               (compute 0)))))))]
             [f3 (rec f3
                   (a0)
                   (lambda (memo)
                     (let ([tmp6 (f2 a0 1 #f memo)] [memo (cdr tmp6)])
                       (cons (car tmp6) memo))))])
         (car (f3 0 (empty-hash)))))))
(6 declined "unsupported recursive syntax")
(7 declined "outside pure scalar grammar")
(8 declined "unsupported recursive syntax")
(9 declined "outside pure scalar grammar")
(10 declined "no substantial overlap in bounded traces")
(11 accepted
    #(refinement
      ((at (xs i) (if (= i 0) (car xs) (at (cdr xs) (- i 1))))
        (pal (xs n)
             (if (< n 2)
                 #t
                 (if (= (car xs) (at xs (- n 1)))
                     (pal (cdr xs) (- n 2))
                     #f)))
        (prefix (xs n) (if (pal xs n) n (prefix xs (- n 1))))
        (best
          (xs)
          (if (null? xs)
              0
              (max (prefix xs (length xs)) (best (cdr xs))))))
      ((dependencies ((0 1) (0 1) (0 1) (0)))
        (probes 35)
        (jobs
          (((function 0) (sites (5 6)) (repeated 525) (constant ()) (guard (0 1))
             (key (0 1))
             (refutations
               ((() (2 ((0 2) 2) ((0 1) 1)) (1) answer)
                 ((1) (2 ((1 1) 2) ((0 1) 1)) (0) answer))))
            ((function 1) (sites (1 7)) (repeated 34) (constant ()) (guard (0 1))
              (key (0 1))
              (refutations
                ((() (2 ((0 3) #f) ((0 1) #t)) (1) answer)
                  ((1) (0 ((1 1) #t) ((2 1) #t)) (0) alias)))))))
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
                                               (cons
                                                 (array-ref data a0)
                                                 memo)
                                               (let ([tmp5 (f0 (+ a0 1)
                                                               (- a1 1)
                                                               #t
                                                               memo)]
                                                     [memo (cdr tmp5)])
                                                 (cons
                                                   (car tmp5)
                                                   memo))))])
                            (if cache
                                (let ([key (+ 0 (* 4 (+ (* a0 radix) a1)))]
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
                    (lambda (a1)
                      (lambda (cache)
                        (lambda (memo)
                          (let ([compute (lambda (ignored)
                                           (if (< a1 2)
                                               (cons #t memo)
                                               (let ([tmp6 (f0 a0
                                                               (- a1 1)
                                                               #t
                                                               memo)]
                                                     [memo (cdr tmp6)])
                                                 (if (= (array-ref data a0)
                                                        (car tmp6))
                                                     (let ([tmp7 (f1 (+ a0
                                                                        1)
                                                                     (- a1
                                                                        2)
                                                                     #t
                                                                     memo)]
                                                           [memo (cdr tmp7)])
                                                       (cons
                                                         (car tmp7)
                                                         memo))
                                                     (cons #f memo)))))])
                            (if cache
                                (let ([key (+ 1 (* 4 (+ (* a0 radix) a1)))]
                                      [saved (hash-get memo key #f)])
                                  (if (if saved
                                          (if (= 1 (car saved))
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
                                              1
                                              (cons
                                                a0
                                                (cons a1 (car out)))))))))
                                (compute 0)))))))]
              [f2 (rec f2
                    (a0)
                    (lambda (a1)
                      (lambda (memo)
                        (let ([tmp1 (f1 a0 a1 #t memo)] [memo (cdr tmp1)])
                          (if (car tmp1)
                              (cons a1 memo)
                              (let ([tmp2 (f2 a0 (- a1 1) memo)]
                                    [memo (cdr tmp2)])
                                (cons (car tmp2) memo)))))))]
              [f3 (rec f3
                    (a0)
                    (lambda (memo)
                      (if (= a0 size)
                          (cons 0 memo)
                          (let ([tmp3 (f2 a0 (- size a0) memo)]
                                [memo (cdr tmp3)])
                            (let ([tmp4 (f3 (+ a0 1) memo)]
                                  [memo (cdr tmp4)])
                              (cons
                                (max (car tmp3) (car tmp4))
                                memo))))))])
          (car (f3 0 (empty-hash)))))))
(12 declined "outside pure scalar grammar")
(13 accepted
    #(refinement
      ((has (xs k n)
            (if (= n 0)
                (= 0 k)
                (if (null? xs)
                    #f
                    (if (has (cdr xs) k n)
                        #t
                        (has (cdr xs) (- k (car xs)) (- n 1))))))
        (solve (xs) (has xs 0 4)))
      ((dependencies ((0 1 2) (0)))
        (probes 35)
        (jobs
          (((function 0) (sites (1 2)) (repeated 758) (constant ()) (guard (0 1 2))
             (key (0 1 2))
             (refutations
               ((() (7 ((1 0 4) #t) ((2 0 4) #f)) (0) answer)
                 ((0) (7 ((2 0 4) #f) ((2 0 3) #t)) (2) answer)
                 ((0 2) (12 ((3 1 2) #f) ((3 3 2) #t)) (1) answer)))))))
      (lambda (input)
        (let ([data (list->array input)]
              [size (array-length data)]
              [radix 1000003]
              [f0 (rec f0
                    (a0)
                    (lambda (a1)
                      (lambda (a2)
                        (lambda (cache)
                          (lambda (memo)
                            (let ([compute (lambda (ignored)
                                             (if (= a2 0)
                                                 (cons (= 0 a1) memo)
                                                 (if (= a0 size)
                                                     (cons #f memo)
                                                     (let ([tmp1 (f0 (+ a0 1)
                                                                     a1 a2
                                                                     #t
                                                                     memo)]
                                                           [memo (cdr tmp1)])
                                                       (if (car tmp1)
                                                           (cons #t memo)
                                                           (let ([tmp2 (f0 (+ a0
                                                                              1)
                                                                           (- a1
                                                                              (array-ref
                                                                                data
                                                                                a0))
                                                                           (- a2
                                                                              1)
                                                                           #t
                                                                           memo)]
                                                                 [memo (cdr tmp2)])
                                                             (cons
                                                               (car tmp2)
                                                               memo)))))))])
                              (if cache
                                  (let ([key (+ 0
                                                (* 2
                                                   (+ (* (+ (* a0 radix)
                                                            a1)
                                                         radix)
                                                      a2)))]
                                        [saved (hash-get memo key #f)])
                                    (if (if saved
                                            (if (= 0 (car saved))
                                                (if (= a0
                                                       (car (cdr saved)))
                                                    (if (= a1
                                                           (car (cdr (cdr saved))))
                                                        (if (= a2
                                                               (car (cdr (cdr (cdr saved)))))
                                                            #t
                                                            #f)
                                                        #f)
                                                    #f)
                                                #f)
                                            #f)
                                        (cons
                                          (cdr (cdr (cdr (cdr saved))))
                                          memo)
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
                                                  (cons
                                                    a1
                                                    (cons
                                                      a2
                                                      (car out))))))))))
                                  (compute 0))))))))]
              [f1 (rec f1
                    (a0)
                    (lambda (memo)
                      (let ([tmp3 (f0 a0 0 4 #f memo)] [memo (cdr tmp3)])
                        (cons (car tmp3) memo))))])
          (car (f1 0 (empty-hash)))))))
