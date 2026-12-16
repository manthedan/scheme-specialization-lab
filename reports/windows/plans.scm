(49 #(ordered-region
      ((reach
         (xs s d)
         (if (null? xs)
             1000000
             (let ([v (+ s (car xs))])
               (if (if (< v 7) #f #t) d (reach (cdr xs) v (+ d 1))))))
        (best
          (xs)
          (if (null? xs)
              1000000
              (min (reach xs 0 1) (best (cdr xs)))))
        (shortest
          (xs)
          (let ([d (best xs)]) (if (= d 1000000) 0 d))))
      ((source
         (hit item -7 (if (< arg z) #f #t) 0 1000000
              (if (= answer 1000000) 0 answer))) (schedule indexed) (dominated (= >))
        (remove-test (if (< z arg) #f #t))
        (retire-test (if (< arg z) #f #t))
        (layouts
          (((time (<)) (score (<)) (retire (< l 0 1 0))
             (reduce (> u -1 0 -1)) (store (> u 0 0 1)) (read #f))
            ((time (>)) (score (>)) (retire (> u -1 0 -1))
              (reduce (< l 0 1 0)) (store (< l -1 -1 0)) (read #f))
            ((time (< >)) (score (<)) (retire (< l 0 1 0))
              (reduce (> u -1 0 -1)) (store (> u 0 0 1)) (read #f))
            ((time (< >)) (score (>)) (retire (> u -1 0 -1))
              (reduce (< l 0 1 0)) (store (< l -1 -1 0)) (read #f)))))
      (lambda (input)
        (let ([capacity (+ 1
                           ((rec size
                              (ys)
                              (if (null? ys) 0 (+ 1 (size (cdr ys)))))
                             input))]
              [l 0]
              [u 0]
              [t 0]
              [key 0]
              [mem (make-array capacity #f)]
              [mem (array-set mem u (cons key t))]
              [u (+ u 1)]
              [answer ((rec scan
                         (xs)
                         (lambda (t)
                           (lambda (l)
                             (lambda (u)
                               (lambda (mem)
                                 (lambda (prefix)
                                   (lambda (best)
                                     (if (null? xs)
                                         best
                                         (let ([item (car xs)]
                                               [key (+ prefix item)]
                                               [cut (- key 7)]
                                               [pair ((rec visit
                                                        (l)
                                                        (lambda (best)
                                                          (if (= l u)
                                                              (cons l best)
                                                              (let ([cell (array-ref
                                                                            mem
                                                                            l)])
                                                                (if (< cut
                                                                       (car cell))
                                                                    (cons
                                                                      l
                                                                      best)
                                                                    (visit
                                                                      (+ l
                                                                         1)
                                                                      (min best
                                                                           (- t
                                                                              (cdr cell)))))))))
                                                       l
                                                       best)]
                                               [l (car pair)]
                                               [best (cdr pair)]
                                               [u (if (< prefix key)
                                                      u
                                                      (if (= l u)
                                                          u
                                                          ((rec visit
                                                             (u)
                                                             (if (= l u)
                                                                 u
                                                                 (let ([cell (array-ref
                                                                               mem
                                                                               (- u
                                                                                  1))])
                                                                   (if (< (car cell)
                                                                          key)
                                                                       u
                                                                       (visit
                                                                         (- u
                                                                            1))))))
                                                            (- u 1))))]
                                               [mem (array-set
                                                      mem
                                                      u
                                                      (cons key t))]
                                               [u (+ u 1)])
                                           (scan (cdr xs) (+ 1 t) l u mem
                                             key best)))))))))) input 1 l u
                        mem 0 1000000)])
          (if (= answer 1000000) 0 answer)))))
(179 #(window-registers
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
       ((source (range 3 (max z arg))) (schedule registers) (dominated (< =))
         (remove-test (if (< arg z) #f #t)) (retire-test (< z arg))
         (layouts
           (((time (<)) (score (>)) (retire (< l 0 1 0))
              (reduce (> u -1 0 -1)) (store (> u 0 0 1))
              (read (< l 0 0 0)))
             ((time (>)) (score (<)) (retire (> u -1 0 -1))
               (reduce (< l 0 1 0)) (store (< l -1 -1 0))
               (read (> u -1 0 0))))))
       (lambda (xs)
         (if (null? xs)
             xs
             (let ([s0 (car xs)] [xs (cdr xs)])
               (if (null? xs)
                   xs
                   (let ([s1 (car xs)] [xs (cdr xs)])
                     ((rec emit
                        (xs)
                        (lambda (s0)
                          (lambda (s1)
                            (if (null? xs)
                                xs
                                (let ([v (car xs)])
                                  (cons
                                    (max s0 (max s1 v))
                                    (emit (cdr xs) s1 v)))))))
                       xs
                       s0
                       s1))))))))
(211 #(ordered-region
       ((size
          (xs remaining)
          (if (if (< 0 remaining) #f #t)
              0
              (if (null? xs)
                  1000000
                  (+ 1 (size (cdr xs) (- remaining (car xs)))))))
         (best
           (xs)
           (if (null? xs)
               1000000
               (min (size xs 100) (best (cdr xs))))))
       ((source
          (hit item -100 (if (< arg z) #f #t) 0 1000000 answer)) (schedule indexed) (dominated (= >))
         (remove-test (if (< z arg) #f #t))
         (retire-test (if (< arg z) #f #t))
         (layouts
           (((time (<)) (score (<)) (retire (< l 0 1 0))
              (reduce (> u -1 0 -1)) (store (> u 0 0 1)) (read #f))
             ((time (>)) (score (>)) (retire (> u -1 0 -1))
               (reduce (< l 0 1 0)) (store (< l -1 -1 0)) (read #f))
             ((time (< >)) (score (<)) (retire (< l 0 1 0))
               (reduce (> u -1 0 -1)) (store (> u 0 0 1)) (read #f))
             ((time (< >)) (score (>)) (retire (> u -1 0 -1))
               (reduce (< l 0 1 0)) (store (< l -1 -1 0)) (read #f)))))
       (lambda (input)
         (let ([capacity (+ 1
                            ((rec size
                               (ys)
                               (if (null? ys) 0 (+ 1 (size (cdr ys)))))
                              input))]
               [l 0]
               [u 0]
               [t 0]
               [key 0]
               [mem (make-array capacity #f)]
               [mem (array-set mem u (cons key t))]
               [u (+ u 1)]
               [answer ((rec scan
                          (xs)
                          (lambda (t)
                            (lambda (l)
                              (lambda (u)
                                (lambda (mem)
                                  (lambda (prefix)
                                    (lambda (best)
                                      (if (null? xs)
                                          best
                                          (let ([item (car xs)]
                                                [key (+ prefix item)]
                                                [cut (- key 100)]
                                                [pair ((rec visit
                                                         (l)
                                                         (lambda (best)
                                                           (if (= l u)
                                                               (cons
                                                                 l
                                                                 best)
                                                               (let ([cell (array-ref
                                                                             mem
                                                                             l)])
                                                                 (if (< cut
                                                                        (car cell))
                                                                     (cons
                                                                       l
                                                                       best)
                                                                     (visit
                                                                       (+ l
                                                                          1)
                                                                       (min best
                                                                            (- t
                                                                               (cdr cell)))))))))
                                                        l
                                                        best)]
                                                [l (car pair)]
                                                [best (cdr pair)]
                                                [u (if (< prefix key)
                                                       u
                                                       (if (= l u)
                                                           u
                                                           ((rec visit
                                                              (u)
                                                              (if (= l u)
                                                                  u
                                                                  (let ([cell (array-ref
                                                                                mem
                                                                                (- u
                                                                                   1))])
                                                                    (if (< (car cell)
                                                                           key)
                                                                        u
                                                                        (visit
                                                                          (- u
                                                                             1))))))
                                                             (- u 1))))]
                                                [mem (array-set
                                                       mem
                                                       u
                                                       (cons key t))]
                                                [u (+ u 1)])
                                            (scan (cdr xs) (+ 1 t) l u mem
                                              key best)))))))))) input 1 l
                         u mem 0 1000000)])
           answer))))
(217 #(rolling-fold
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
       ((source (rolling max)) (schedule inverse))
       (lambda (input)
         ((rec seed
            (xs)
            (lambda (left)
              (lambda (acc)
                (if (= left 0)
                    ((rec slide
                       (out)
                       (lambda (in)
                         (lambda (sum)
                           (if (null? in)
                               sum
                               (max sum
                                    (slide
                                      (cdr out)
                                      (cdr in)
                                      (+ (- sum (car out)) (car in))))))))
                      input
                      xs
                      acc)
                    (seed (cdr xs) (- left 1) (+ acc (car xs)))))))
           input
           ((rec measure-pairs
              (ys)
              (if (null? ys)
                  0
                  (if (null? (cdr ys))
                      0
                      (+ 1 (measure-pairs (cdr (cdr ys)))))))
             input)
           0))))
(220 #(ordered-region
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
       ((source (range half-plus-one (max z arg))) (schedule indexed) (dominated (< =))
         (remove-test (if (< arg z) #f #t)) (retire-test (< z arg))
         (layouts
           (((time (<)) (score (>)) (retire (< l 0 1 0))
              (reduce (> u -1 0 -1)) (store (> u 0 0 1))
              (read (< l 0 0 0)))
             ((time (>)) (score (<)) (retire (> u -1 0 -1))
               (reduce (< l 0 1 0)) (store (< l -1 -1 0))
               (read (> u -1 0 0))))))
       (lambda (input)
         (let ([capacity (+ 1
                            ((rec measure-pairs
                               (ys)
                               (if (null? ys)
                                   0
                                   (if (null? (cdr ys))
                                       0
                                       (+ 1
                                          (measure-pairs
                                            (cdr (cdr ys)))))))
                              input))])
           ((rec scan
              (xs)
              (lambda (t)
                (lambda (l)
                  (lambda (u)
                    (lambda (mem)
                      (if (null? xs)
                          '()
                          (let ([key (car xs)]
                                [cut (- (+ 1 t) capacity)]
                                [l ((rec visit
                                      (l)
                                      (if (= l u)
                                          l
                                          (let ([cell (array-ref
                                                        mem
                                                        (let ([i l])
                                                          (if (< i 0)
                                                              (+ i
                                                                 capacity)
                                                              (if (< i
                                                                     capacity)
                                                                  i
                                                                  (- i
                                                                     capacity)))))])
                                            (if (< (cdr cell) cut)
                                                (visit (+ l 1))
                                                l))))
                                     l)]
                                [u ((rec visit
                                      (u)
                                      (if (= l u)
                                          u
                                          (let ([cell (array-ref
                                                        mem
                                                        (let ([i (- u 1)])
                                                          (if (< i 0)
                                                              (+ i
                                                                 capacity)
                                                              (if (< i
                                                                     capacity)
                                                                  i
                                                                  (- i
                                                                     capacity)))))])
                                            (if (< key (car cell))
                                                u
                                                (visit (- u 1))))))
                                     u)]
                                [mem (array-set
                                       mem
                                       (let ([i u])
                                         (if (< i 0)
                                             (+ i capacity)
                                             (if (< i capacity)
                                                 i
                                                 (- i capacity))))
                                       (cons key t))]
                                [u (+ u 1)])
                            (if (< cut 0)
                                (let ([shift (if (< l 0)
                                                 capacity
                                                 (if (< l capacity)
                                                     0
                                                     (- 0 capacity)))])
                                  (scan (cdr xs) (+ t 1) (+ l shift)
                                    (+ u shift) mem))
                                (cons
                                  (car (array-ref
                                         mem
                                         (let ([i l])
                                           (if (< i 0)
                                               (+ i capacity)
                                               (if (< i capacity)
                                                   i
                                                   (- i capacity))))))
                                  (let ([shift (if (< l 0)
                                                   capacity
                                                   (if (< l capacity)
                                                       0
                                                       (- 0 capacity)))])
                                    (scan (cdr xs) (+ t 1) (+ l shift)
                                      (+ u shift) mem))))))))))) input 0 0 0 (make-array capacity #f))))))
(221 #(ordered-region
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
       ((source (range half-plus-one (if (< arg z) arg z))) (schedule indexed) (dominated (= >))
         (remove-test (if (< z arg) #f #t)) (retire-test (< z arg))
         (layouts
           (((time (<)) (score (<)) (retire (< l 0 1 0))
              (reduce (> u -1 0 -1)) (store (> u 0 0 1))
              (read (< l 0 0 0)))
             ((time (>)) (score (>)) (retire (> u -1 0 -1))
               (reduce (< l 0 1 0)) (store (< l -1 -1 0))
               (read (> u -1 0 0))))))
       (lambda (input)
         (let ([capacity (+ 1
                            ((rec measure-pairs
                               (ys)
                               (if (null? ys)
                                   0
                                   (if (null? (cdr ys))
                                       0
                                       (+ 1
                                          (measure-pairs
                                            (cdr (cdr ys)))))))
                              input))])
           ((rec scan
              (xs)
              (lambda (t)
                (lambda (l)
                  (lambda (u)
                    (lambda (mem)
                      (if (null? xs)
                          '()
                          (let ([key (car xs)]
                                [cut (- (+ 1 t) capacity)]
                                [l ((rec visit
                                      (l)
                                      (if (= l u)
                                          l
                                          (let ([cell (array-ref
                                                        mem
                                                        (let ([i l])
                                                          (if (< i 0)
                                                              (+ i
                                                                 capacity)
                                                              (if (< i
                                                                     capacity)
                                                                  i
                                                                  (- i
                                                                     capacity)))))])
                                            (if (< (cdr cell) cut)
                                                (visit (+ l 1))
                                                l))))
                                     l)]
                                [u ((rec visit
                                      (u)
                                      (if (= l u)
                                          u
                                          (let ([cell (array-ref
                                                        mem
                                                        (let ([i (- u 1)])
                                                          (if (< i 0)
                                                              (+ i
                                                                 capacity)
                                                              (if (< i
                                                                     capacity)
                                                                  i
                                                                  (- i
                                                                     capacity)))))])
                                            (if (< (car cell) key)
                                                u
                                                (visit (- u 1))))))
                                     u)]
                                [mem (array-set
                                       mem
                                       (let ([i u])
                                         (if (< i 0)
                                             (+ i capacity)
                                             (if (< i capacity)
                                                 i
                                                 (- i capacity))))
                                       (cons key t))]
                                [u (+ u 1)])
                            (if (< cut 0)
                                (let ([shift (if (< l 0)
                                                 capacity
                                                 (if (< l capacity)
                                                     0
                                                     (- 0 capacity)))])
                                  (scan (cdr xs) (+ t 1) (+ l shift)
                                    (+ u shift) mem))
                                (cons
                                  (car (array-ref
                                         mem
                                         (let ([i l])
                                           (if (< i 0)
                                               (+ i capacity)
                                               (if (< i capacity)
                                                   i
                                                   (- i capacity))))))
                                  (let ([shift (if (< l 0)
                                                   capacity
                                                   (if (< l capacity)
                                                       0
                                                       (- 0 capacity)))])
                                    (scan (cdr xs) (+ t 1) (+ l shift)
                                      (+ u shift) mem))))))))))) input 0 0 0 (make-array capacity #f))))))
(222 #(ordered-region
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
       ((source (range parameter (max z arg))) (schedule indexed) (dominated (< =))
         (remove-test (if (< arg z) #f #t)) (retire-test (< z arg))
         (layouts
           (((time (<)) (score (>)) (retire (< l 0 1 0))
              (reduce (> u -1 0 -1)) (store (> u 0 0 1))
              (read (< l 0 0 0)))
             ((time (>)) (score (<)) (retire (> u -1 0 -1))
               (reduce (< l 0 1 0)) (store (< l -1 -1 0))
               (read (> u -1 0 0))))))
       (lambda (input)
         (lambda (capacity)
           (if (< capacity 1)
               '()
               (if (< ((rec size
                         (ys)
                         (if (null? ys) 0 (+ 1 (size (cdr ys)))))
                        input)
                      capacity)
                   '()
                   ((rec scan
                      (xs)
                      (lambda (t)
                        (lambda (l)
                          (lambda (u)
                            (lambda (mem)
                              (if (null? xs)
                                  '()
                                  (let ([key (car xs)]
                                        [cut (- (+ 1 t) capacity)]
                                        [l ((rec visit
                                              (l)
                                              (if (= l u)
                                                  l
                                                  (let ([cell (array-ref
                                                                mem
                                                                (let ([i l])
                                                                  (if (< i
                                                                         0)
                                                                      (+ i
                                                                         capacity)
                                                                      (if (< i
                                                                             capacity)
                                                                          i
                                                                          (- i
                                                                             capacity)))))])
                                                    (if (< (cdr cell) cut)
                                                        (visit (+ l 1))
                                                        l))))
                                             l)]
                                        [u ((rec visit
                                              (u)
                                              (if (= l u)
                                                  u
                                                  (let ([cell (array-ref
                                                                mem
                                                                (let ([i (- u
                                                                            1)])
                                                                  (if (< i
                                                                         0)
                                                                      (+ i
                                                                         capacity)
                                                                      (if (< i
                                                                             capacity)
                                                                          i
                                                                          (- i
                                                                             capacity)))))])
                                                    (if (< key (car cell))
                                                        u
                                                        (visit (- u 1))))))
                                             u)]
                                        [mem (array-set
                                               mem
                                               (let ([i u])
                                                 (if (< i 0)
                                                     (+ i capacity)
                                                     (if (< i capacity)
                                                         i
                                                         (- i capacity))))
                                               (cons key t))]
                                        [u (+ u 1)])
                                    (if (< cut 0)
                                        (let ([shift (if (< l 0)
                                                         capacity
                                                         (if (< l capacity)
                                                             0
                                                             (- 0
                                                                capacity)))])
                                          (scan (cdr xs) (+ t 1)
                                            (+ l shift) (+ u shift) mem))
                                        (cons
                                          (car (array-ref
                                                 mem
                                                 (let ([i l])
                                                   (if (< i 0)
                                                       (+ i capacity)
                                                       (if (< i capacity)
                                                           i
                                                           (- i
                                                              capacity))))))
                                          (let ([shift (if (< l 0)
                                                           capacity
                                                           (if (< l
                                                                  capacity)
                                                               0
                                                               (- 0
                                                                  capacity)))])
                                            (scan (cdr xs) (+ t 1)
                                              (+ l shift) (+ u shift)
                                              mem))))))))))) input 0 0 0 (make-array capacity #f))))))))
