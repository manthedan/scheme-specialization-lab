(8 #(live-return
     ((sum (xs) (if (null? xs) 0 (+ (car xs) (sum (cdr xs)))))
       (scan
         (xs left)
         (if (null? xs)
             0
             (+ (if (= left (sum (cdr xs))) 1 0)
                (scan (cdr xs) (+ left (car xs))))))
       (pivots (xs) (scan xs 0)))
     ((demand
        ((reads (#f #t #f))
          (advance (1 2 2))
          (live-after (0))
          (classes (0 1 2))
          (last-use 1)))
       (singleton (+ item right))
       (update (+ item right))
       (forward (+ left item))
       (read (if (= left right) 1 0)))
     (lambda (input)
       (car ((rec walk
               (xs)
               (lambda (left)
                 (if (null? xs)
                     (cons 0 0)
                     (let ([item (car xs)]
                           [child (walk (cdr xs) (+ left item))]
                           [right (cdr child)]
                           [here (+ item right)])
                       (cons
                         (+ (if (= left right) 1 0) (car child))
                         here)))))
              input
              0)))))
(20 #(live-return
      ((product
         (xs)
         (if (null? xs) 1 (* (car xs) (product (cdr xs)))))
        (omit
          (xs left)
          (if (null? xs)
              xs
              (cons
                (* left (product (cdr xs)))
                (omit (cdr xs) (* left (car xs))))))
        (products (xs) (omit xs 1)))
      ((demand
         ((reads (#f #t #f))
           (advance (1 2 2))
           (live-after (0))
           (classes (0 1 2))
           (last-use 1)))
        (singleton (* item right))
        (update (* item right))
        (forward (* left item))
        (read (* left right)))
      (lambda (input)
        (car ((rec walk
                (xs)
                (lambda (left)
                  (if (null? xs)
                      (cons '() 1)
                      (let ([item (car xs)]
                            [child (walk (cdr xs) (* left item))]
                            [right (cdr child)]
                            [here (* item right)])
                        (cons (cons (* left right) (car child)) here)))))
               input
               1)))))
(21 #(live-return
      ((low (xs)
            (if (null? (cdr xs))
                (car xs)
                (min (car xs) (low (cdr xs)))))
        (scan
          (xs top)
          (if (null? xs)
              0
              (+ (if (if (< (low xs) top) #f #t) 1 0)
                 (scan (cdr xs) (max top (car xs))))))
        (count (xs) (if (null? xs) 0 (scan (cdr xs) (car xs)))))
      ((demand
         ((reads (#t #t #f))
           (advance (1 2 2))
           (live-after (0))
           (classes (0 1 2))
           (last-use 1)))
        (singleton item)
        (update (min item right))
        (forward (max left item))
        (read (if (if (< here left) #f #t) 1 0)))
      (lambda (input)
        (if (null? input)
            0
            (car ((rec walk
                    (xs)
                    (lambda (left)
                      (if (null? xs)
                          (cons 0 0)
                          (let ([item (car xs)]
                                [child (walk (cdr xs) (max left item))]
                                [right (cdr child)]
                                [here (if (null? (cdr xs))
                                          item
                                          (min item right))])
                            (cons
                              (+ (if (if (< here left) #f #t) 1 0)
                                 (car child))
                              here)))))
                   (cdr input)
                   (car input)))))))
(24 #(live-moments
      ((extend
         (xs even acc)
         (if (null? xs)
             0
             (let ([s (+ acc (car xs))])
               (+ (if even (* s s) 0)
                  (extend (cdr xs) (if even #f #t) s)))))
        (mass
          (xs)
          (if (null? xs) 0 (+ (extend xs #f 0) (mass (cdr xs))))))
      ((demand
         ((reads (#f #t))
           (advance (1 0))
           (live-after (0 1))
           (classes (0 1))
           (last-use unbounded)))
        (modes (#f #t))
        (increment item)
        (observation
          (((now now) . 1) ((now origin) . -2) ((origin origin) . 1)))
        (slots ((0 . 0) (0 . 1) (0 . 2) (1 . 0) (1 . 1) (1 . 2))))
      (lambda (input)
        ((rec step
           (xs)
           (lambda (before)
             (lambda (total)
               (lambda (m0-0)
                 (lambda (m0-1)
                   (lambda (m0-2)
                     (lambda (m1-0)
                       (lambda (m1-1)
                         (lambda (m1-2)
                           (if (null? xs)
                               total
                               (let ([item (car xs)] [now (+ before item)])
                                 (step (cdr xs) now
                                   (+ total
                                      (+ (+ (* (* now now) m1-0)
                                            (* (* -2 now) m1-1))
                                         m1-2))
                                   m1-0 m1-1 m1-2 (+ m0-0 1)
                                   (+ m0-1 before)
                                   (+ m0-2 (* before before)))))))))))))) input 0 0 0 0 0 0 0 0))))
(36 #(live-rows
      ((edit
         (a b)
         (if (null? a)
             (* 2 (length b))
             (if (null? b)
                 (length a)
                 (let ([d (- (car a) (car b))])
                   (min (+ 1 (edit (cdr a) b))
                        (min (+ 2 (edit a (cdr b)))
                             (+ (max d (- 0 d))
                                (edit (cdr a) (cdr b))))))))))
      ((depth 1)
        (edges ((0 1) (1 0) (1 1)))
        (demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (columns
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (cells
          (((* 2 0) (* 2 j))
            (i (min (+ 1 (read 1 0))
                    (min (+ 2 (read 0 1))
                         (+ (max (- a0 b0) (- 0 (- a0 b0)))
                            (read 1 1))))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons -1 (cons '() '()))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (let ([rest (if (null? ys)
                                                             '()
                                                             (walk
                                                               (cdr ys)
                                                               (- j 1)
                                                               (if (null?
                                                                     r1)
                                                                   r1
                                                                   (cdr r1))))])
                                               (cons
                                                 (if (= i 0)
                                                     (if (= j 0)
                                                         (* 2 0)
                                                         (* 2 j))
                                                     (if (= j 0)
                                                         i
                                                         (min (+ 1
                                                                 (car r1))
                                                              (min (+ 2
                                                                      (car rest))
                                                                   (+ (max (- (car xs)
                                                                              (car ys))
                                                                           (- 0
                                                                              (- (car xs)
                                                                                 (car ys))))
                                                                      (car (cdr r1)))))))
                                                 rest)))))
                                        columns
                                        width
                                        r1)])
                             (cons i (cons row '()))))
                          input)])
            (car (car (cdr answer))))))))
(37 #(live-rows
      ((ways
         (a b)
         (if (if (null? a) #t (null? b))
             1
             (+ (if (if (< (+ 1 (car b)) (car a)) #f #t)
                    (ways (cdr a) b)
                    0)
                (if (if (< (+ 1 (car a)) (car b)) #f #t)
                    (ways a (cdr b))
                    0)))))
      ((depth 1)
        (edges ((0 1) (1 0)))
        (demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (columns
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (cells
          ((1 1)
            (1 (+ (if (if (< (+ 1 b0) a0) #f #t) (read 1 0) 0)
                  (if (if (< (+ 1 a0) b0) #f #t) (read 0 1) 0))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons -1 (cons '() '()))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (let ([rest (if (null? ys)
                                                             '()
                                                             (walk
                                                               (cdr ys)
                                                               (- j 1)
                                                               (if (null?
                                                                     r1)
                                                                   r1
                                                                   (cdr r1))))])
                                               (cons
                                                 (if (= i 0)
                                                     1
                                                     (if (= j 0)
                                                         1
                                                         (+ (if (if (< (+ 1
                                                                          (car ys))
                                                                       (car xs))
                                                                    #f
                                                                    #t)
                                                                (car r1)
                                                                0)
                                                            (if (if (< (+ 1
                                                                          (car xs))
                                                                       (car ys))
                                                                    #f
                                                                    #t)
                                                                (car rest)
                                                                0))))
                                                 rest)))))
                                        columns
                                        width
                                        r1)])
                             (cons i (cons row '()))))
                          input)])
            (car (car (cdr answer))))))))
(48 #(live-intervals
      ((extend
         (xs low)
         (if (null? xs)
             0
             (let ([m (min low (car xs))]) (+ m (extend (cdr xs) m)))))
        (total
          (xs)
          (if (null? xs)
              0
              (+ (extend xs (car xs)) (total (cdr xs))))))
      ((demand
         ((reads (#t))
           (advance (0))
           (live-after (0))
           (classes (0))
           (last-use unbounded))) (selector (min z arg)) (key (min item item))
        (reward (+ 0 h)) (boundaries (((<) (= >)) ((< =) (>))))
        (replacement-lifetimes nested))
      (lambda (input)
        (cdr (cdr ((rec visit
                     (xs)
                     (lambda (t)
                       (lambda (left)
                         (lambda (parent)
                           (lambda (prior)
                             (if (null? xs)
                                 (cons xs (cons t prior))
                                 (let ([item (car xs)]
                                       [incoming (min item item)])
                                   (if (if (< left 0)
                                           #t
                                           (< parent incoming))
                                       (let ([i t]
                                             [h incoming]
                                             [child (visit (cdr xs) (+ 1 i)
                                                      i h 0)]
                                             [t (car (cdr child))]
                                             [inside (cdr (cdr child))])
                                         (visit (car child) t left parent
                                           (+ prior
                                              (+ inside
                                                 (* (* (- i left) (- t i))
                                                    h)))))
                                       (cons xs (cons t prior)))))))))) input 0 -1 0 0))))))
(54 #(live-rows
      ((cost
         (a b)
         (if (null? a)
             (length b)
             (if (null? b)
                 (length a)
                 (min (+ 1 (cost (cdr a) b))
                      (min (+ 1 (cost a (cdr b)))
                           (min (+ (if (= (car a) (car b)) 0 1)
                                   (cost (cdr a) (cdr b)))
                                (if (if (pair? (cdr a))
                                        (if (pair? (cdr b))
                                            (if (= (car a) (car (cdr b)))
                                                (= (car (cdr a)) (car b))
                                                #f)
                                            #f)
                                        #f)
                                    (+ 1
                                       (cost (cdr (cdr a)) (cdr (cdr b))))
                                    1000000))))))))
      ((depth 2)
        (edges ((0 1) (1 0) (1 1) (2 2)))
        (demand
          ((reads (#t #t #t #f))
            (advance (1 2 3 3))
            (live-after (0 1))
            (classes (0 1 2 3))
            (last-use 2)))
        (columns
          ((reads (#t #t #t #f))
            (advance (1 2 3 3))
            (live-after (0 1))
            (classes (0 1 2 3))
            (last-use 2)))
        (cells
          ((0 1 j)
            (1 (min (+ 1 (read 1 0))
                    (min (+ 1 (read 0 1))
                         (min (+ (if (= a0 b0) 0 1) (read 1 1)) 1000000)))
               (min (+ 1 (read 1 0))
                    (min (+ 1 (read 0 1))
                         (min (+ (if (= a0 b0) 0 1) (read 1 1)) 1000000))))
            (i (min (+ 1 (read 1 0))
                    (min (+ 1 (read 0 1))
                         (min (+ (if (= a0 b0) 0 1) (read 1 1)) 1000000)))
               (min (+ 1 (read 1 0))
                    (min (+ 1 (read 0 1))
                         (min (+ (if (= a0 b0) 0 1) (read 1 1))
                              (if (if (= a0 b1) (= a1 b0) #f)
                                  (+ 1 (read 2 2))
                                  1000000))))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons
                                             -1
                                             (cons '() (cons '() '())))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [r2 (car (cdr (cdr prev)))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (lambda (r2)
                                               (let ([rest (if (null? ys)
                                                               '()
                                                               (walk
                                                                 (cdr ys)
                                                                 (- j 1)
                                                                 (if (null?
                                                                       r1)
                                                                     r1
                                                                     (cdr r1))
                                                                 (if (null?
                                                                       r2)
                                                                     r2
                                                                     (cdr r2))))])
                                                 (cons
                                                   (if (= i 0)
                                                       (if (= j 0)
                                                           0
                                                           (if (= j 1)
                                                               1
                                                               j))
                                                       (if (= i 1)
                                                           (if (= j 0)
                                                               1
                                                               (min (+ 1
                                                                       (car r1))
                                                                    (min (+ 1
                                                                            (car rest))
                                                                         (min (+ (if (= (car xs)
                                                                                        (car ys))
                                                                                     0
                                                                                     1)
                                                                                 (car (cdr r1)))
                                                                              1000000))))
                                                           (if (= j 0)
                                                               i
                                                               (if (= j 1)
                                                                   (min (+ 1
                                                                           (car r1))
                                                                        (min (+ 1
                                                                                (car rest))
                                                                             (min (+ (if (= (car xs)
                                                                                            (car ys))
                                                                                         0
                                                                                         1)
                                                                                     (car (cdr r1)))
                                                                                  1000000)))
                                                                   (min (+ 1
                                                                           (car r1))
                                                                        (min (+ 1
                                                                                (car rest))
                                                                             (min (+ (if (= (car xs)
                                                                                            (car ys))
                                                                                         0
                                                                                         1)
                                                                                     (car (cdr r1)))
                                                                                  (if (if (= (car xs)
                                                                                             (car (cdr ys)))
                                                                                          (= (car (cdr xs))
                                                                                             (car ys))
                                                                                          #f)
                                                                                      (+ 1
                                                                                         (car (cdr (cdr r2))))
                                                                                      1000000))))))))
                                                   rest))))))
                                        columns
                                        width
                                        r1
                                        r2)])
                             (cons i (cons row (cons r1 '())))))
                          input)])
            (car (car (cdr answer))))))))
(56 #(live-rows
      ((count
         (a b)
         (if (if (null? a) #t (null? b))
             0
             (+ (+ (count (cdr a) b) (count a (cdr b)))
                (if (= (car a) (car b))
                    1
                    (- 0 (count (cdr a) (cdr b))))))))
      ((depth 1)
        (edges ((0 1) (1 0) (1 1)))
        (demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (columns
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (cells
          ((0 0)
            (0 (+ (+ (read 1 0) (read 0 1))
                  (if (= a0 b0) 1 (- 0 (read 1 1))))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons -1 (cons '() '()))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (let ([rest (if (null? ys)
                                                             '()
                                                             (walk
                                                               (cdr ys)
                                                               (- j 1)
                                                               (if (null?
                                                                     r1)
                                                                   r1
                                                                   (cdr r1))))])
                                               (cons
                                                 (if (= i 0)
                                                     0
                                                     (if (= j 0)
                                                         0
                                                         (+ (+ (car r1)
                                                               (car rest))
                                                            (if (= (car xs)
                                                                   (car ys))
                                                                1
                                                                (- 0
                                                                   (car (cdr r1)))))))
                                                 rest)))))
                                        columns
                                        width
                                        r1)])
                             (cons i (cons row '()))))
                          input)])
            (car (car (cdr answer))))))))
(66 #(live-rows
      ((distance
         (xs ys)
         (if (null? xs)
             (length ys)
             (if (null? ys)
                 (length xs)
                 (if (= (car xs) (car ys))
                     (distance (cdr xs) (cdr ys))
                     (+ 1
                        (min (distance (cdr xs) ys)
                             (min (distance xs (cdr ys))
                                  (distance (cdr xs) (cdr ys))))))))))
      ((depth 1)
        (edges ((0 1) (1 0) (1 1)))
        (demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (columns
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (cells
          ((0 j)
            (i (if (= a0 b0)
                   (read 1 1)
                   (+ 1 (min (read 1 0) (min (read 0 1) (read 1 1)))))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons -1 (cons '() '()))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (let ([rest (if (null? ys)
                                                             '()
                                                             (walk
                                                               (cdr ys)
                                                               (- j 1)
                                                               (if (null?
                                                                     r1)
                                                                   r1
                                                                   (cdr r1))))])
                                               (cons
                                                 (if (= i 0)
                                                     (if (= j 0) 0 j)
                                                     (if (= j 0)
                                                         i
                                                         (if (= (car xs)
                                                                (car ys))
                                                             (car (cdr r1))
                                                             (+ 1
                                                                (min (car r1)
                                                                     (min (car rest)
                                                                          (car (cdr r1))))))))
                                                 rest)))))
                                        columns
                                        width
                                        r1)])
                             (cons i (cons row '()))))
                          input)])
            (car (car (cdr answer))))))))
(67 #(live-rows
      ((common
         (left right)
         (if (null? left)
             0
             (if (null? right)
                 0
                 (if (= (car left) (car right))
                     (+ 1 (common (cdr left) (cdr right)))
                     (max (common left (cdr right))
                          (common (cdr left) right)))))))
      ((depth 1)
        (edges ((0 1) (1 0) (1 1)))
        (demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (columns
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (cells
          ((0 0)
            (0 (if (= a0 b0)
                   (+ 1 (read 1 1))
                   (max (read 0 1) (read 1 0)))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons -1 (cons '() '()))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (let ([rest (if (null? ys)
                                                             '()
                                                             (walk
                                                               (cdr ys)
                                                               (- j 1)
                                                               (if (null?
                                                                     r1)
                                                                   r1
                                                                   (cdr r1))))])
                                               (cons
                                                 (if (= i 0)
                                                     0
                                                     (if (= j 0)
                                                         0
                                                         (if (= (car xs)
                                                                (car ys))
                                                             (+ 1
                                                                (car (cdr r1)))
                                                             (max (car rest)
                                                                  (car r1)))))
                                                 rest)))))
                                        columns
                                        width
                                        r1)])
                             (cons i (cons row '()))))
                          input)])
            (car (car (cdr answer))))))))
(68 #(live-rows
      ((paths
         (a b)
         (if (null? a)
             1
             (if (null? b) 1 (+ (paths a (cdr b)) (paths (cdr a) b))))))
      ((depth 1)
        (edges ((0 1) (1 0)))
        (demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (columns
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (cells ((1 1) (1 (+ (read 0 1) (read 1 0))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons -1 (cons '() '()))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (let ([rest (if (null? ys)
                                                             '()
                                                             (walk
                                                               (cdr ys)
                                                               (- j 1)
                                                               (if (null?
                                                                     r1)
                                                                   r1
                                                                   (cdr r1))))])
                                               (cons
                                                 (if (= i 0)
                                                     1
                                                     (if (= j 0)
                                                         1
                                                         (+ (car rest)
                                                            (car r1))))
                                                 rest)))))
                                        columns
                                        width
                                        r1)])
                             (cons i (cons row '()))))
                          input)])
            (car (car (cdr answer))))))))
(69 #(live-rows
      ((embeddings
         (xs pattern)
         (if (null? pattern)
             1
             (if (null? xs)
                 0
                 (+ (embeddings (cdr xs) pattern)
                    (if (= (car xs) (car pattern))
                        (embeddings (cdr xs) (cdr pattern))
                        0))))))
      ((depth 1)
        (edges ((1 0) (1 1)))
        (demand
          ((reads (#f #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (columns
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (cells
          ((1 0) (1 (+ (read 1 0) (if (= a0 b0) (read 1 1) 0))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons -1 (cons '() '()))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (let ([rest (if (null? ys)
                                                             '()
                                                             (walk
                                                               (cdr ys)
                                                               (- j 1)
                                                               (if (null?
                                                                     r1)
                                                                   r1
                                                                   (cdr r1))))])
                                               (cons
                                                 (if (= i 0)
                                                     (if (= j 0) 1 0)
                                                     (if (= j 0)
                                                         1
                                                         (+ (car r1)
                                                            (if (= (car xs)
                                                                   (car ys))
                                                                (car (cdr r1))
                                                                0))))
                                                 rest)))))
                                        columns
                                        width
                                        r1)])
                             (cons i (cons row '()))))
                          input)])
            (car (car (cdr answer))))))))
(70 #(live-rows
      ((cost
         (a b)
         (if (null? a)
             (if (null? b) 0 (+ (car b) (cost a (cdr b))))
             (if (null? b)
                 (+ (car a) (cost (cdr a) b))
                 (if (= (car a) (car b))
                     (cost (cdr a) (cdr b))
                     (min (+ (car a) (cost (cdr a) b))
                          (+ (car b) (cost a (cdr b)))))))))
      ((depth 1)
        (edges ((0 1) (1 0) (1 1)))
        (demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (columns
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
        (cells
          ((0 (+ b0 (read 0 1)))
            ((+ a0 (read 1 0))
              (if (= a0 b0)
                  (read 1 1)
                  (min (+ a0 (read 1 0)) (+ b0 (read 0 1))))))))
      (lambda (input)
        (lambda (columns)
          (let ([width ((rec size
                          (zs)
                          (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                         columns)]
                [answer ((rec visit
                           (xs)
                           (let ([prev (if (null? xs)
                                           (cons -1 (cons '() '()))
                                           (visit (cdr xs)))]
                                 [i (+ 1 (car prev))]
                                 [r1 (car (cdr prev))]
                                 [row ((rec walk
                                         (ys)
                                         (lambda (j)
                                           (lambda (r1)
                                             (let ([rest (if (null? ys)
                                                             '()
                                                             (walk
                                                               (cdr ys)
                                                               (- j 1)
                                                               (if (null?
                                                                     r1)
                                                                   r1
                                                                   (cdr r1))))])
                                               (cons
                                                 (if (= i 0)
                                                     (if (= j 0)
                                                         0
                                                         (+ (car ys)
                                                            (car rest)))
                                                     (if (= j 0)
                                                         (+ (car xs)
                                                            (car r1))
                                                         (if (= (car xs)
                                                                (car ys))
                                                             (car (cdr r1))
                                                             (min (+ (car xs)
                                                                     (car r1))
                                                                  (+ (car ys)
                                                                     (car rest))))))
                                                 rest)))))
                                        columns
                                        width
                                        r1)])
                             (cons i (cons row '()))))
                          input)])
            (car (car (cdr answer))))))))
(100 #(live-rows
       ((scs (x y)
             (if (null? x)
                 (length y)
                 (if (null? y)
                     (length x)
                     (if (= (car x) (car y))
                         (+ 1 (scs (cdr x) (cdr y)))
                         (+ 1 (min (scs (cdr x) y) (scs x (cdr y)))))))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((0 j)
             (i (if (= a0 b0)
                    (+ 1 (read 1 1))
                    (+ 1 (min (read 1 0) (read 0 1))))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      (if (= j 0) 0 j)
                                                      (if (= j 0)
                                                          i
                                                          (if (= (car xs)
                                                                 (car ys))
                                                              (+ 1
                                                                 (car (cdr r1)))
                                                              (+ 1
                                                                 (min (car r1)
                                                                      (car rest))))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(101 #(live-rows
       ((fits
          (p s)
          (if (null? p)
              (null? s)
              (if (= 0 (car p))
                  (if (fits (cdr p) s)
                      #t
                      (if (pair? s) (fits p (cdr s)) #f))
                  (if (pair? s)
                      (if (= (car p) (car s)) (fits (cdr p) (cdr s)) #f)
                      #f)))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((#t #f)
             ((if (= 0 a0) (if (read 1 0) #t #f) #f)
               (if (= 0 a0)
                   (if (read 1 0) #t (read 0 1))
                   (if (= a0 b0) (read 1 1) #f))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      (if (= j 0) #t #f)
                                                      (if (= j 0)
                                                          (if (= 0
                                                                 (car xs))
                                                              (if (car r1)
                                                                  #t
                                                                  #f)
                                                              #f)
                                                          (if (= 0
                                                                 (car xs))
                                                              (if (car r1)
                                                                  #t
                                                                  (car rest))
                                                              (if (= (car xs)
                                                                     (car ys))
                                                                  (car (cdr r1))
                                                                  #f))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(102 #(live-rows
       ((warp
          (a b)
          (if (null? a)
              (if (null? b) 0 1000000)
              (if (null? b)
                  1000000
                  (let ([d (- (car a) (car b))])
                    (+ (* d d)
                       (min (warp a (cdr b))
                            (min (warp (cdr a) b)
                                 (warp (cdr a) (cdr b))))))))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((0 1000000)
             (1000000
               (+ (* (- a0 b0) (- a0 b0))
                  (min (read 0 1) (min (read 1 0) (read 1 1))))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      (if (= j 0)
                                                          0
                                                          1000000)
                                                      (if (= j 0)
                                                          1000000
                                                          (+ (* (- (car xs)
                                                                   (car ys))
                                                                (- (car xs)
                                                                   (car ys)))
                                                             (min (car rest)
                                                                  (min (car r1)
                                                                       (car (cdr r1)))))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(103 #(live-rows
       ((dot (xs ys)
             (if (if (null? xs) #t (null? ys))
                 0
                 (max (dot xs (cdr ys))
                      (max (dot (cdr xs) ys)
                           (+ (* (car xs) (car ys))
                              (dot (cdr xs) (cdr ys))))))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((0 0)
             (0 (max (read 0 1)
                     (max (read 1 0) (+ (* a0 b0) (read 1 1))))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      0
                                                      (if (= j 0)
                                                          0
                                                          (max (car rest)
                                                               (max (car r1)
                                                                    (+ (* (car xs)
                                                                          (car ys))
                                                                       (car (cdr r1)))))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(104 #(live-rows
       ((paths
          (a b)
          (if (if (null? a) #t (null? b))
              1
              (+ (paths (cdr a) (cdr b))
                 (+ (paths (cdr a) b) (paths a (cdr b)))))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((1 1) (1 (+ (read 1 1) (+ (read 1 0) (read 0 1)))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      1
                                                      (if (= j 0)
                                                          1
                                                          (+ (car (cdr r1))
                                                             (+ (car r1)
                                                                (car rest)))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(105 #(live-rows
       ((paths
          (a b)
          (if (if (null? a) #t (null? b))
              1
              (if (= (car a) (car b))
                  0
                  (+ (paths (cdr a) b) (paths a (cdr b)))))))
       ((depth 1)
         (edges ((0 1) (1 0)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((1 1) (1 (if (= a0 b0) 0 (+ (read 1 0) (read 0 1)))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      1
                                                      (if (= j 0)
                                                          1
                                                          (if (= (car xs)
                                                                 (car ys))
                                                              0
                                                              (+ (car r1)
                                                                 (car rest)))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(106 #(live-rows
       ((score
          (a b)
          (if (null? a)
              (- 0 (length b))
              (if (null? b)
                  (- 0 (length a))
                  (max (- (score (cdr a) b) 1)
                       (max (- (score a (cdr b)) 1)
                            (+ (if (= (car a) (car b)) 2 -3)
                               (score (cdr a) (cdr b)))))))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           (((- 0 0) (- 0 j))
             ((- 0 i)
               (max (- (read 1 0) 1)
                    (max (- (read 0 1) 1)
                         (+ (if (= a0 b0) 2 -3) (read 1 1))))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      (if (= j 0)
                                                          (- 0 0)
                                                          (- 0 j))
                                                      (if (= j 0)
                                                          (- 0 i)
                                                          (max (- (car r1)
                                                                  1)
                                                               (max (- (car rest)
                                                                       1)
                                                                    (+ (if (= (car xs)
                                                                              (car ys))
                                                                           2
                                                                           -3)
                                                                       (car (cdr r1)))))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(107 #(live-rows
       ((links
          (xs ys)
          (if (if (null? xs) #t (null? ys))
              0
              (let ([d (- (car xs) (car ys))])
                (max (links (cdr xs) ys)
                     (max (links xs (cdr ys))
                          (if (< (* d d) 2)
                              (+ 1 (links (cdr xs) (cdr ys)))
                              0)))))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((0 0)
             (0 (max (read 1 0)
                     (max (read 0 1)
                          (if (< (* (- a0 b0) (- a0 b0)) 2)
                              (+ 1 (read 1 1))
                              0)))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      0
                                                      (if (= j 0)
                                                          0
                                                          (max (car r1)
                                                               (max (car rest)
                                                                    (if (< (* (- (car xs)
                                                                                 (car ys))
                                                                              (- (car xs)
                                                                                 (car ys)))
                                                                           2)
                                                                        (+ 1
                                                                           (car (cdr r1)))
                                                                        0)))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(171 #(live-intervals
       ((extend
          (xs h w)
          (if (null? xs)
              0
              (let ([m (min h (car xs))])
                (max (* m (+ w 1)) (extend (cdr xs) m (+ w 1))))))
         (area
           (xs)
           (if (null? xs)
               0
               (max (extend xs 1000000 0) (area (cdr xs))))))
       ((demand
          ((reads (#t))
            (advance (0))
            (live-after (0))
            (classes (0))
            (last-use unbounded))) (selector (min z arg)) (key (min 1000000 item))
         (reward (max h h)) (boundaries (((<) (= >)) ((< =) (>))))
         (replacement-lifetimes nested))
       (lambda (input)
         (cdr (cdr ((rec visit
                      (xs)
                      (lambda (t)
                        (lambda (left)
                          (lambda (parent)
                            (lambda (prior)
                              (if (null? xs)
                                  (cons xs (cons t prior))
                                  (let ([item (car xs)]
                                        [incoming (min 1000000 item)])
                                    (if (if (< left 0)
                                            #t
                                            (< parent incoming))
                                        (let ([i t]
                                              [h incoming]
                                              [child (visit (cdr xs)
                                                       (+ 1 i) i h 0)]
                                              [t (car (cdr child))]
                                              [inside (cdr (cdr child))])
                                          (visit (car child) t left parent
                                            (max prior
                                                 (max inside
                                                      (max h
                                                           (+ (* h
                                                                 (- (- t
                                                                       left)
                                                                    2))
                                                              h))))))
                                        (cons xs (cons t prior)))))))))) input 0 -1 0 0))))))
(177 #(live-return
       ((right
          (xs)
          (if (null? xs) 0 (max (car xs) (right (cdr xs)))))
         (water
           (xs left)
           (if (null? xs)
               0
               (+ (max 0 (- (min left (right xs)) (car xs)))
                  (water (cdr xs) (max left (car xs))))))
         (trap (xs) (water xs 0)))
       ((demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
         (singleton (max item right))
         (update (max item right))
         (forward (max left item))
         (read (max 0 (- (min left here) item))))
       (lambda (input)
         (car ((rec walk
                 (xs)
                 (lambda (left)
                   (if (null? xs)
                       (cons 0 0)
                       (let ([item (car xs)]
                             [child (walk (cdr xs) (max left item))]
                             [right (cdr child)]
                             [here (max item right)])
                         (cons
                           (+ (max 0 (- (min left here) item)) (car child))
                           here)))))
                input
                0)))))
(179 #(live-intervals
       ((windows
          (xs)
          (if (null? xs)
              xs
              (if (null? (cdr xs))
                  (cdr xs)
                  (if (null? (cdr (cdr xs)))
                      (cdr (cdr xs))
                      (cons
                        (max (car xs)
                             (max (car (cdr xs)) (car (cdr (cdr xs)))))
                        (windows (cdr xs))))))))
       ((demand
          ((reads (#t #t #t #f))
            (advance (1 2 3 3))
            (live-after (0 1))
            (classes (0 1 2 3))
            (last-use 2))) (selector (max z arg)) (key item) (reward #f)
         (boundaries (((>) (< =)) ((= >) (<))))
         (replacement-lifetimes nested))
       (lambda (input)
         (let ([k 3])
           ((cdr (cdr ((rec visit
                         (xs)
                         (lambda (t)
                           (lambda (left)
                             (lambda (parent)
                               (lambda (prior)
                                 (if (null? xs)
                                     (cons xs (cons t prior))
                                     (let ([item (car xs)] [incoming item])
                                       (if (if (< left 0)
                                               #t
                                               (< incoming parent))
                                           (let ([i t]
                                                 [h incoming]
                                                 [child (visit (cdr xs) (+ 1 i)
                                                          i h
                                                          (lambda (tail)
                                                            tail))]
                                                 [t (car (cdr child))]
                                                 [inside (cdr (cdr child))])
                                             (visit (car child) t left parent
                                               (let ([n (- (min i (- t k))
                                                           (max left
                                                                (- i k)))])
                                                 (lambda (tail)
                                                   (prior
                                                     ((rec emit
                                                        (n)
                                                        (lambda (ys)
                                                          (if (< n 1)
                                                              ys
                                                              (emit
                                                                (- n 1)
                                                                (cons
                                                                  h
                                                                  ys)))))
                                                       n
                                                       (inside tail)))))))
                                           (cons xs (cons t prior)))))))))) input 0 -1 0 (lambda (tail) tail))))
             '())))))
(205 #(live-rows
       ((ways
          (a b)
          (if (if (null? a) #t (null? b))
              1
              (+ (+ (ways (cdr a) b) (ways a (cdr b)))
                 (if (= (car a) (car b)) (ways (cdr a) (cdr b)) 0)))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((1 1)
             (1 (+ (+ (read 1 0) (read 0 1))
                   (if (= a0 b0) (read 1 1) 0))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      1
                                                      (if (= j 0)
                                                          1
                                                          (+ (+ (car r1)
                                                                (car rest))
                                                             (if (= (car xs)
                                                                    (car ys))
                                                                 (car (cdr r1))
                                                                 0))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(206 #(live-rows
       ((path
          (a b)
          (if (if (null? a) #t (null? b))
              0
              (let ([d (- (car a) (car b))])
                (+ (max d (- 0 d))
                   (min (path a (cdr b)) (path (cdr a) b)))))))
       ((depth 1)
         (edges ((0 1) (1 0)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((0 0)
             (0 (+ (max (- a0 b0) (- 0 (- a0 b0)))
                   (min (read 0 1) (read 1 0)))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      0
                                                      (if (= j 0)
                                                          0
                                                          (+ (max (- (car xs)
                                                                     (car ys))
                                                                  (- 0
                                                                     (- (car xs)
                                                                        (car ys))))
                                                             (min (car rest)
                                                                  (car r1)))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(207 #(live-rows
       ((pairs
          (a b)
          (if (if (null? a) #t (null? b))
              0
              (+ (if (= (car a) (car b)) 1 0)
                 (- (+ (pairs (cdr a) b) (pairs a (cdr b)))
                    (pairs (cdr a) (cdr b)))))))
       ((depth 1)
         (edges ((0 1) (1 0) (1 1)))
         (demand
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (columns
           ((reads (#t #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((0 0)
             (0 (+ (if (= a0 b0) 1 0)
                   (- (+ (read 1 0) (read 0 1)) (read 1 1)))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons -1 (cons '() '()))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (let ([rest (if (null? ys)
                                                              '()
                                                              (walk
                                                                (cdr ys)
                                                                (- j 1)
                                                                (if (null?
                                                                      r1)
                                                                    r1
                                                                    (cdr r1))))])
                                                (cons
                                                  (if (= i 0)
                                                      0
                                                      (if (= j 0)
                                                          0
                                                          (+ (if (= (car xs)
                                                                    (car ys))
                                                                 1
                                                                 0)
                                                             (- (+ (car r1)
                                                                   (car rest))
                                                                (car (cdr r1))))))
                                                  rest)))))
                                         columns
                                         width
                                         r1)])
                              (cons i (cons row '()))))
                           input)])
             (car (car (cdr answer))))))))
(213 #(live-moments
       ((starts
          (xs odd acc)
          (if (null? xs)
              0
              (let ([s (+ acc (car xs))])
                (+ (if odd s 0) (starts (cdr xs) (if odd #f #t) s)))))
         (total
           (xs)
           (if (null? xs) 0 (+ (starts xs #t 0) (total (cdr xs))))))
       ((demand
          ((reads (#t #f))
            (advance (1 0))
            (live-after (0 1))
            (classes (0 1))
            (last-use unbounded)))
         (modes (#t #f))
         (increment item)
         (observation (((now) . 1) ((origin) . -1)))
         (slots ((0 . 0) (0 . 1) (1 . 0) (1 . 1))))
       (lambda (input)
         ((rec step
            (xs)
            (lambda (before)
              (lambda (total)
                (lambda (m0-0)
                  (lambda (m0-1)
                    (lambda (m1-0)
                      (lambda (m1-1)
                        (if (null? xs)
                            total
                            (let ([item (car xs)] [now (+ before item)])
                              (step (cdr xs) now
                                (+ total
                                   (+ (* now (+ m0-0 1))
                                      (* -1 (+ m0-1 before))))
                                m1-0 m1-1 (+ m0-0 1)
                                (+ m0-1 before))))))))))) input 0 0 0 0 0
           0))))
(217 #(live-difference
       ((half
          (xs)
          (if (if (null? xs) #t (null? (cdr xs)))
              0
              (+ 1 (half (cdr (cdr xs))))))
         (first
           (xs n)
           (if (= n 0) 0 (+ (car xs) (first (cdr xs) (- n 1)))))
         (scan
           (xs n)
           (if (= (length xs) n)
               (first xs n)
               (max (first xs n) (scan (cdr xs) n))))
         (largest (xs) (scan xs (half xs))))
       ((demand
          ((reads (ages-below half))
            (advance (+ age 1))
            (live-after (< (+ age 1) half))
            (last-use (- half 1))))
         (boundaries ((1 incoming half) (-1 old 0)))
         (delta (+ incoming (* -1 old)))
         (reduce max))
       (lambda (input)
         ((rec init
            (xs)
            (lambda (k)
              (lambda (total)
                (if (= k 0)
                    ((rec step
                       (a)
                       (lambda (b)
                         (lambda (sum)
                           (if (null? b)
                               sum
                               (max sum
                                    (step
                                      (cdr a)
                                      (cdr b)
                                      (+ sum
                                         (+ (car b) (* -1 (car a))))))))))
                      input
                      xs
                      total)
                    (init (cdr xs) (- k 1) (+ total (car xs)))))))
           input
           ((rec measure
              (ys)
              (if (null? ys)
                  0
                  (if (null? (cdr ys)) 0 (+ 1 (measure (cdr (cdr ys)))))))
             input)
           0))))
(220 #(live-intervals
       ((half
          (xs)
          (if (if (null? xs) #t (null? (cdr xs)))
              0
              (+ 1 (half (cdr (cdr xs))))))
         (end (xs) (if (null? xs) xs (end (cdr xs))))
         (peak
           (xs n)
           (if (= n 1)
               (car xs)
               (max (car xs) (peak (cdr xs) (- n 1)))))
         (scan
           (xs k)
           (if (< (length xs) k)
               (end xs)
               (cons (peak xs k) (scan (cdr xs) k))))
         (windows (xs) (scan xs (+ 1 (half xs)))))
       ((demand
          ((reads (ages-below half-plus-one))
            (advance (+ age 1))
            (live-after (< (+ age 1) half-plus-one))
            (last-use (- half-plus-one 1)))) (selector (max z arg)) (key item) (reward #f)
         (boundaries (((>) (< =)) ((= >) (<))))
         (replacement-lifetimes nested))
       (lambda (input)
         (let ([k (+ 1
                     ((rec measure
                        (ys)
                        (if (null? ys)
                            0
                            (if (null? (cdr ys))
                                0
                                (+ 1 (measure (cdr (cdr ys)))))))
                       input))])
           ((cdr (cdr ((rec visit
                         (xs)
                         (lambda (t)
                           (lambda (left)
                             (lambda (parent)
                               (lambda (prior)
                                 (if (null? xs)
                                     (cons xs (cons t prior))
                                     (let ([item (car xs)] [incoming item])
                                       (if (if (< left 0)
                                               #t
                                               (< incoming parent))
                                           (let ([i t]
                                                 [h incoming]
                                                 [child (visit (cdr xs) (+ 1 i)
                                                          i h
                                                          (lambda (tail)
                                                            tail))]
                                                 [t (car (cdr child))]
                                                 [inside (cdr (cdr child))])
                                             (visit (car child) t left parent
                                               (let ([n (- (min i (- t k))
                                                           (max left
                                                                (- i k)))])
                                                 (lambda (tail)
                                                   (prior
                                                     ((rec emit
                                                        (n)
                                                        (lambda (ys)
                                                          (if (< n 1)
                                                              ys
                                                              (emit
                                                                (- n 1)
                                                                (cons
                                                                  h
                                                                  ys)))))
                                                       n
                                                       (inside tail)))))))
                                           (cons xs (cons t prior)))))))))) input 0 -1 0 (lambda (tail) tail))))
             '())))))
(221 #(live-intervals
       ((pairs
          (xs)
          (if (if (null? xs) #t (null? (cdr xs)))
              0
              (+ 1 (pairs (cdr (cdr xs))))))
         (empty (ys) (if (null? ys) ys (empty (cdr ys))))
         (low (vs count)
              (if (= count 1)
                  (car vs)
                  (let ([y (low (cdr vs) (- count 1))])
                    (if (< y (car vs)) y (car vs)))))
         (collect
           (vs width)
           (if (< (length vs) width)
               (empty vs)
               (cons (low vs width) (collect (cdr vs) width))))
         (answers (values) (collect values (+ 1 (pairs values)))))
       ((demand
          ((reads (ages-below half-plus-one))
            (advance (+ age 1))
            (live-after (< (+ age 1) half-plus-one))
            (last-use (- half-plus-one 1)))) (selector (if (< arg z) arg z)) (key item) (reward #f)
         (boundaries (((<) (= >)) ((< =) (>))))
         (replacement-lifetimes nested))
       (lambda (input)
         (let ([k (+ 1
                     ((rec measure
                        (ys)
                        (if (null? ys)
                            0
                            (if (null? (cdr ys))
                                0
                                (+ 1 (measure (cdr (cdr ys)))))))
                       input))])
           ((cdr (cdr ((rec visit
                         (xs)
                         (lambda (t)
                           (lambda (left)
                             (lambda (parent)
                               (lambda (prior)
                                 (if (null? xs)
                                     (cons xs (cons t prior))
                                     (let ([item (car xs)] [incoming item])
                                       (if (if (< left 0)
                                               #t
                                               (< parent incoming))
                                           (let ([i t]
                                                 [h incoming]
                                                 [child (visit (cdr xs) (+ 1 i)
                                                          i h
                                                          (lambda (tail)
                                                            tail))]
                                                 [t (car (cdr child))]
                                                 [inside (cdr (cdr child))])
                                             (visit (car child) t left parent
                                               (let ([n (- (min i (- t k))
                                                           (max left
                                                                (- i k)))])
                                                 (lambda (tail)
                                                   (prior
                                                     ((rec emit
                                                        (n)
                                                        (lambda (ys)
                                                          (if (< n 1)
                                                              ys
                                                              (emit
                                                                (- n 1)
                                                                (cons
                                                                  h
                                                                  ys)))))
                                                       n
                                                       (inside tail)))))))
                                           (cons xs (cons t prior)))))))))) input 0 -1 0 (lambda (tail) tail))))
             '())))))
(222 #(live-intervals
       ((empty (xs) (if (null? xs) xs (empty (cdr xs))))
         (fold-window
           (xs w)
           (if (= w 1)
               (car xs)
               (max (car xs) (fold-window (cdr xs) (- w 1)))))
         (each
           (xs width left)
           (if (= left 0)
               (empty xs)
               (cons
                 (fold-window xs width)
                 (each (cdr xs) width (- left 1)))))
         (windows
           (xs k)
           (if (if (< k 1) #t (< (length xs) k))
               (empty xs)
               (each xs k (+ 1 (- (length xs) k))))))
       ((demand
          ((reads (ages-below parameter))
            (advance (+ age 1))
            (live-after (< (+ age 1) parameter))
            (last-use (- parameter 1)))) (selector (max z arg)) (key item) (reward #f)
         (boundaries (((>) (< =)) ((= >) (<))))
         (replacement-lifetimes nested))
       (lambda (input)
         (lambda (k)
           (if (< k 1)
               '()
               ((cdr (cdr ((rec visit
                             (xs)
                             (lambda (t)
                               (lambda (left)
                                 (lambda (parent)
                                   (lambda (prior)
                                     (if (null? xs)
                                         (cons xs (cons t prior))
                                         (let ([item (car xs)]
                                               [incoming item])
                                           (if (if (< left 0)
                                                   #t
                                                   (< incoming parent))
                                               (let ([i t]
                                                     [h incoming]
                                                     [child (visit (cdr xs)
                                                              (+ 1 i) i h
                                                              (lambda (tail)
                                                                tail))]
                                                     [t (car (cdr child))]
                                                     [inside (cdr (cdr child))])
                                                 (visit (car child) t left
                                                   parent
                                                   (let ([n (- (min i
                                                                    (- t
                                                                       k))
                                                               (max left
                                                                    (- i
                                                                       k)))])
                                                     (lambda (tail)
                                                       (prior
                                                         ((rec emit
                                                            (n)
                                                            (lambda (ys)
                                                              (if (< n 1)
                                                                  ys
                                                                  (emit
                                                                    (- n 1)
                                                                    (cons
                                                                      h
                                                                      ys)))))
                                                           n
                                                           (inside
                                                             tail)))))))
                                               (cons
                                                 xs
                                                 (cons t prior)))))))))) input 0 -1 0 (lambda (tail) tail))))
                 '()))))))
(223 #(live-rows
       ((cost
          (a b)
          (if (null? a)
              (length b)
              (if (null? b)
                  (length a)
                  (+ (cost a (cdr b))
                     (if (if (pair? (cdr a)) (pair? (cdr (cdr a))) #f)
                         (cost (cdr (cdr (cdr a))) (cdr b))
                         (car a)))))))
       ((depth 3)
         (edges ((0 1) (3 1)))
         (demand
           ((reads (#t #f #f #t #f))
             (advance (1 2 3 4 4))
             (live-after (0 1 2))
             (classes (0 1 2 3 4))
             (last-use 3)))
         (columns
           ((reads (#f #t #f))
             (advance (1 2 2))
             (live-after (0))
             (classes (0 1 2))
             (last-use 1)))
         (cells
           ((0 1 2 j)
             (1 (+ (read 0 1) a0) (+ (read 0 1) a0) (+ (read 0 1) a0))
             (2 (+ (read 0 1) a0) (+ (read 0 1) a0) (+ (read 0 1) a0))
             (i (+ (read 0 1) (read 3 1))
                (+ (read 0 1) (read 3 1))
                (+ (read 0 1) (read 3 1))))))
       (lambda (input)
         (lambda (columns)
           (let ([width ((rec size
                           (zs)
                           (if (null? zs) 0 (+ 1 (size (cdr zs)))))
                          columns)]
                 [answer ((rec visit
                            (xs)
                            (let ([prev (if (null? xs)
                                            (cons
                                              -1
                                              (cons
                                                '()
                                                (cons '() (cons '() '()))))
                                            (visit (cdr xs)))]
                                  [i (+ 1 (car prev))]
                                  [r1 (car (cdr prev))]
                                  [r2 (car (cdr (cdr prev)))]
                                  [r3 (car (cdr (cdr (cdr prev))))]
                                  [row ((rec walk
                                          (ys)
                                          (lambda (j)
                                            (lambda (r1)
                                              (lambda (r2)
                                                (lambda (r3)
                                                  (let ([rest (if (null?
                                                                    ys)
                                                                  '()
                                                                  (walk
                                                                    (cdr ys)
                                                                    (- j 1)
                                                                    (if (null?
                                                                          r1)
                                                                        r1
                                                                        (cdr r1))
                                                                    (if (null?
                                                                          r2)
                                                                        r2
                                                                        (cdr r2))
                                                                    (if (null?
                                                                          r3)
                                                                        r3
                                                                        (cdr r3))))])
                                                    (cons
                                                      (if (= i 0)
                                                          (if (= j 0)
                                                              0
                                                              (if (= j 1)
                                                                  1
                                                                  (if (= j
                                                                         2)
                                                                      2
                                                                      j)))
                                                          (if (= i 1)
                                                              (if (= j 0)
                                                                  1
                                                                  (+ (car rest)
                                                                     (car xs)))
                                                              (if (= i 2)
                                                                  (if (= j
                                                                         0)
                                                                      2
                                                                      (+ (car rest)
                                                                         (car xs)))
                                                                  (if (= j
                                                                         0)
                                                                      i
                                                                      (+ (car rest)
                                                                         (car (cdr r3)))))))
                                                      rest))))))) columns
                                         width r1 r2 r3)])
                              (cons i (cons row (cons r1 (cons r2 '()))))))
                           input)])
             (car (car (cdr answer))))))))
(224 #(live-moments
       ((walk
          (vs state x)
          (if (null? vs)
              0
              (let ([w (+ x (- (* 2 (car vs)) 1))])
                (+ (if (= state 2) (* w (* w w)) 0)
                   (walk (cdr vs) (if (= state 2) 0 (+ state 1)) w)))))
         (all (vs)
              (if (null? vs) 0 (+ (walk vs 0 1/2) (all (cdr vs))))))
       ((demand
          ((reads (#f #f #t))
            (advance (1 2 0))
            (live-after (0 1 2))
            (classes (0 1 2))
            (last-use unbounded)))
         (modes (0 1 2))
         (increment (- (* 2 item) 1))
         (observation
           ((() . 1/8) ((now) . 3/4) ((now now) . 3/2) ((now now now) . 1)
             ((now now origin) . -3) ((now origin) . -3)
             ((now origin origin) . 3) ((origin) . -3/4)
             ((origin origin) . 3/2) ((origin origin origin) . -1)))
         (slots
           ((0 . 0) (0 . 1) (0 . 2) (0 . 3) (1 . 0) (1 . 1) (1 . 2)
             (1 . 3) (2 . 0) (2 . 1) (2 . 2) (2 . 3))))
       (lambda (input)
         ((rec step
            (xs)
            (lambda (before)
              (lambda (total)
                (lambda (m0-0)
                  (lambda (m0-1)
                    (lambda (m0-2)
                      (lambda (m0-3)
                        (lambda (m1-0)
                          (lambda (m1-1)
                            (lambda (m1-2)
                              (lambda (m1-3)
                                (lambda (m2-0)
                                  (lambda (m2-1)
                                    (lambda (m2-2)
                                      (lambda (m2-3)
                                        (if (null? xs)
                                            total
                                            (let ([item (car xs)]
                                                  [now (+ before
                                                          (- (* 2 item)
                                                             1))])
                                              (step (cdr xs) now
                                                (+ total
                                                   (+ (+ (+ (+ (+ (+ (+ (+ (+ (* 1/8
                                                                                 m2-0)
                                                                              (* (* 3/4
                                                                                    now)
                                                                                 m2-0))
                                                                           (* (* 3/2
                                                                                 (* now
                                                                                    now))
                                                                              m2-0))
                                                                        (* (* (* now
                                                                                 now)
                                                                              now)
                                                                           m2-0))
                                                                     (* (* -3
                                                                           (* now
                                                                              now))
                                                                        m2-1))
                                                                  (* (* -3
                                                                        now)
                                                                     m2-1))
                                                               (* (* 3 now)
                                                                  m2-2))
                                                            (* -3/4 m2-1))
                                                         (* 3/2 m2-2))
                                                      (* -1 m2-3)))
                                                m2-0 m2-1 m2-2 m2-3
                                                (+ m0-0 1) (+ m0-1 before)
                                                (+ m0-2 (* before before))
                                                (+ m0-3
                                                   (* (* before before)
                                                      before))
                                                m1-0 m1-1 m1-2
                                                m1-3)))))))))))))))))) input 0 0 0 0 0 0 0 0 0 0 0 0 0 0))))
(225 #(live-moments
       ((go (vs flag x)
            (if (null? vs)
                0
                (let ([y (+ x (car vs))])
                  (+ (if flag y y) (go (cdr vs) (if flag #f #t) y)))))
         (answer
           (vs)
           (if (null? vs) 0 (+ (go vs #t 0) (answer (cdr vs))))))
       ((demand
          ((reads (#t #t))
            (advance (1 0))
            (live-after (0 1))
            (classes (0 0))
            (last-use unbounded)))
         (modes (#t #f))
         (increment item)
         (observation (((now) . 1) ((origin) . -1)))
         (slots ((0 . 0) (0 . 1))))
       (lambda (input)
         ((rec step
            (xs)
            (lambda (before)
              (lambda (total)
                (lambda (m0-0)
                  (lambda (m0-1)
                    (if (null? xs)
                        total
                        (let ([item (car xs)] [now (+ before item)])
                          (step (cdr xs) now
                            (+ total
                               (+ (* now (+ m0-0 1))
                                  (* -1 (+ m0-1 before))))
                            (+ m0-0 1) (+ m0-1 before))))))))) input 0 0 0
           0))))
(226 #(live-intervals
       ((visit
          (xs h age)
          (if (null? xs)
              0
              (let ([k (max h (- (car xs) 2))])
                (+ (+ (* k age) (* k k)) (visit (cdr xs) k (+ 1 age))))))
         (measure
           (xs)
           (if (null? xs)
               0
               (+ (visit xs -3/2 -2) (measure (cdr xs))))))
       ((demand
          ((reads (#t))
            (advance (0))
            (live-after (0))
            (classes (0))
            (last-use unbounded))) (selector (max z arg)) (key (max -3/2 (- item 2)))
         (reward (+ h (+ (* h h) (* h -2))))
         (boundaries (((>) (< =)) ((= >) (<))))
         (replacement-lifetimes nested))
       (lambda (input)
         (cdr (cdr ((rec visit
                      (xs)
                      (lambda (t)
                        (lambda (left)
                          (lambda (parent)
                            (lambda (prior)
                              (if (null? xs)
                                  (cons xs (cons t prior))
                                  (let ([item (car xs)]
                                        [incoming (max -3/2 (- item 2))])
                                    (if (if (< left 0)
                                            #t
                                            (< incoming parent))
                                        (let ([i t]
                                              [h incoming]
                                              [child (visit (cdr xs)
                                                       (+ 1 i) i h 0)]
                                              [t (car (cdr child))]
                                              [inside (cdr (cdr child))])
                                          (visit (car child) t left parent
                                            (+ prior
                                               (+ inside
                                                  (* (* (- i left) (- t i))
                                                     (+ (* h
                                                           (* 1/2
                                                              (- (- t left)
                                                                 2)))
                                                        (+ (* h h)
                                                           (* h -2))))))))
                                        (cons xs (cons t prior)))))))))) input 0 -1 0 0))))))
(227 #(live-return
       ((hi (vs)
            (if (null? (cdr vs)) (car vs) (max (car vs) (hi (cdr vs)))))
         (tally
           (vs prev)
           (if (null? vs)
               0
               (+ (if (< (hi vs) (+ prev 1/2)) 2 -1)
                  (tally (cdr vs) (min prev (car vs))))))
         (count (vs) (if (null? vs) 0 (tally (cdr vs) (car vs)))))
       ((demand
          ((reads (#t #t #f))
            (advance (1 2 2))
            (live-after (0))
            (classes (0 1 2))
            (last-use 1)))
         (singleton item)
         (update (max item right))
         (forward (min left item))
         (read (if (< here (+ left 1/2)) 2 -1)))
       (lambda (input)
         (if (null? input)
             0
             (car ((rec walk
                     (xs)
                     (lambda (left)
                       (if (null? xs)
                           (cons 0 0)
                           (let ([item (car xs)]
                                 [child (walk (cdr xs) (min left item))]
                                 [right (cdr child)]
                                 [here (if (null? (cdr xs))
                                           item
                                           (max item right))])
                             (cons
                               (+ (if (< here (+ left 1/2)) 2 -1)
                                  (car child))
                               here)))))
                    (cdr input)
                    (car input)))))))
(228 #(live-difference
       ((empty (xs) (if (null? xs) xs (empty (cdr xs))))
         (total
           (xs w)
           (if (= w 0) 0 (+ (car xs) (total (cdr xs) (- w 1)))))
         (each
           (xs width left)
           (if (= left 0)
               (empty xs)
               (cons (total xs width) (each (cdr xs) width (- left 1)))))
         (windows
           (xs k)
           (if (if (< k 1) #t (< (length xs) k))
               (empty xs)
               (each xs k (+ 1 (- (length xs) k))))))
       ((demand
          ((reads (ages-below parameter))
            (advance (+ age 1))
            (live-after (< (+ age 1) parameter))
            (last-use (- parameter 1))))
         (boundaries ((1 incoming parameter) (-1 old 0)))
         (delta (+ incoming (* -1 old)))
         (reduce cons))
       (lambda (input)
         (lambda (width)
           (if (< width 1)
               '()
               ((rec init
                  (xs)
                  (lambda (k)
                    (lambda (total)
                      (if (= k 0)
                          ((rec step
                             (a)
                             (lambda (b)
                               (lambda (sum)
                                 (if (null? b)
                                     (cons sum b)
                                     (cons
                                       sum
                                       (step
                                         (cdr a)
                                         (cdr b)
                                         (+ sum
                                            (+ (car b)
                                               (* -1 (car a))))))))))
                            input
                            xs
                            total)
                          (if (null? xs)
                              xs
                              (init
                                (cdr xs)
                                (- k 1)
                                (+ total (car xs))))))))
                 input
                 width
                 0))))))
