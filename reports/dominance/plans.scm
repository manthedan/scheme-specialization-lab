(48 #(grouped-scan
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
      ((selected (>)) (selector (min z arg)) (reachable (< = >))
        (initial (min item item))
        (transfer ((< . stay) (= . join) (> . join)))
        (reward (+ 0 h)) (summary count)
        (layouts
          (((< >)
             rescan
             ((empty cons new nil)
               (< cons old (recur new))
               (= recur both)
               (> recur both)))
            ((<) rescan
                 ((empty cons new nil)
                   (< cons old (recur new))
                   (= recur both)
                   (> recur both)))
            ((>) linear
                 ((empty cons new nil)
                   (< cons new rows)
                   (= cons both tail)
                   (> recur both))))))
      (lambda (input)
        ((rec scan
           (xs)
           (lambda (t)
             (lambda (rows)
               (lambda (best)
                 (if (null? xs)
                     ((rec finish
                        (ys)
                        (lambda (best)
                          (if (null? ys)
                              best
                              (let ([head (car ys)]
                                    [h (car head)]
                                    [since (car (cdr head))]
                                    [data (cdr (cdr head))])
                                (finish
                                  (cdr ys)
                                  (+ best (* (- t since) (* data h))))))))
                       rows
                       best)
                     (let ([item (car xs)]
                           [key (min item item)]
                           [next ((rec edit
                                    (rows)
                                    (lambda (pending)
                                      (lambda (best)
                                        (if (null? rows)
                                            (cons
                                              best
                                              (cons
                                                (cons key (cons t pending))
                                                '()))
                                            (let ([head (car rows)]
                                                  [h (car head)]
                                                  [since (car (cdr head))]
                                                  [data (cdr (cdr head))])
                                              (if (< h key)
                                                  (cons
                                                    best
                                                    (cons
                                                      (cons
                                                        key
                                                        (cons t pending))
                                                      rows))
                                                  (if (= h key)
                                                      (cons
                                                        (+ best
                                                           (* (- t since)
                                                              (* data h)))
                                                        (cons
                                                          (cons
                                                            key
                                                            (cons
                                                              t
                                                              (+ pending
                                                                 data)))
                                                          (cdr rows)))
                                                      (edit
                                                        (cdr rows)
                                                        (+ pending data)
                                                        (+ best
                                                           (* (- t since)
                                                              (* data
                                                                 h)))))))))))
                                   rows
                                   1
                                   best)])
                       (scan (cdr xs) (+ t 1) (cdr next) (car next))))))))
          input
          0
          '()
          0))))
(171 #(grouped-scan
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
       ((selected (>)) (selector (min z arg)) (reachable (< =))
         (initial (min 1000000 item))
         (transfer ((< . stay) (= . join) (> . join)))
         (reward (max h h)) (summary earliest)
         (layouts
           (((< >)
              rescan
              ((empty cons new nil)
                (< cons old (recur new))
                (= recur both)
                (> recur both)))
             ((<) rescan
                  ((empty cons new nil)
                    (< cons old (recur new))
                    (= recur both)
                    (> recur both)))
             ((>) linear
                  ((empty cons new nil)
                    (< cons new rows)
                    (= cons both tail)
                    (> recur both))))))
       (lambda (input)
         ((rec scan
            (xs)
            (lambda (t)
              (lambda (rows)
                (lambda (best)
                  (if (null? xs)
                      ((rec finish
                         (ys)
                         (lambda (best)
                           (if (null? ys)
                               best
                               (let ([head (car ys)]
                                     [h (car head)]
                                     [since (car (cdr head))]
                                     [data (cdr (cdr head))])
                                 (finish
                                   (cdr ys)
                                   (max best
                                        (+ (* h (- (- t 1) data)) h)))))))
                        rows
                        best)
                      (let ([item (car xs)]
                            [key (min 1000000 item)]
                            [next ((rec edit
                                     (rows)
                                     (lambda (pending)
                                       (lambda (best)
                                         (if (null? rows)
                                             (cons
                                               best
                                               (cons
                                                 (cons
                                                   key
                                                   (cons t pending))
                                                 '()))
                                             (let ([head (car rows)]
                                                   [h (car head)]
                                                   [since (car (cdr head))]
                                                   [data (cdr (cdr head))])
                                               (if (< h key)
                                                   (cons
                                                     best
                                                     (cons
                                                       (cons
                                                         key
                                                         (cons t pending))
                                                       rows))
                                                   (if (= h key)
                                                       (cons
                                                         (max best
                                                              (+ (* h
                                                                    (- (- t
                                                                          1)
                                                                       data))
                                                                 h))
                                                         (cons
                                                           (cons
                                                             key
                                                             (cons
                                                               t
                                                               (min pending
                                                                    data)))
                                                           (cdr rows)))
                                                       (edit
                                                         (cdr rows)
                                                         (min pending data)
                                                         (max best
                                                              (+ (* h
                                                                    (- (- t
                                                                          1)
                                                                       data))
                                                                 h))))))))))
                                    rows
                                    t
                                    best)])
                        (scan (cdr xs) (+ t 1) (cdr next) (car next))))))))
           input
           0
           '()
           0))))
(219 #(simulation
       ((can (xs lower left)
             (if (= left 0)
                 #t
                 (if (null? xs)
                     #f
                     (if (can (cdr xs) lower left)
                         #t
                         (if (< lower (car xs))
                             (can (cdr xs) (car xs) (- left 1))
                             #f)))))
         (triplet (xs) (can xs 0 3)))
       ((guard (< z arg)) (successor arg) (simulates (< =))
         (eliminations (((>) (1 0 1)))) (merge min) (partitions 3))
       (lambda (input)
         ((rec walk
            (xs)
            (lambda (s0)
              (lambda (s1)
                (if (null? xs)
                    #f
                    (let ([item (car xs)])
                      (if (if s1 (< s1 item) #f)
                          #t
                          (walk
                            (cdr xs)
                            (if (< 0 item) (if s0 (min item s0) item) s0)
                            (if (if s0 (< s0 item) #f)
                                (if s1 (min item s1) item)
                                s1))))))))
           input
           #f
           #f))))
