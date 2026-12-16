(((responses () (()) (0) (1)) accept)
  ((responses (number mode) ((2)) (0) (1))
    reject
    "query leaves mode partition"
    (()))
  ((responses (number mode) ((2)) (0 1) ((+ 1 (* -1 z)) z))
    reject
    "query leaves mode partition"
    (()))
  ((responses
     (number mode)
     ((2))
     (0 1 -1)
     ((+ 1 (* -1 (* z z)))
       (+ (* 1/2 z) (* 1/2 (* z z)))
       (+ (* -1/2 z) (* 1/2 (* z z)))))
    reject
    "query leaves mode partition"
    (()))
  ((responses
     (number mode)
     ((2))
     (0 1 -1 2)
     ((+ 1
         (+ (* -1/2 z) (+ (* -1 (* z z)) (* 1/2 (* z (* z z))))))
       (+ z (+ (* 1/2 (* z z)) (* -1/2 (* z (* z z)))))
       (+ (* -1/3 z) (+ (* 1/2 (* z z)) (* -1/6 (* z (* z z)))))
       (+ (* -1/6 z) (* 1/6 (* z (* z z))))))
    reject
    "query leaves mode partition"
    (()))
  ((events (1 (old 1) (old 1)) (1 head (old 1)))
    reject
    "prepend counterexample"
    ((0 1 (old 1))))
  ((events (1 (old 2) (old 1)) (2 head (old 2)))
    reject
    "prepend counterexample"
    ((0 1 (old 2))))
  ((events (2 (old 1) (old 2)) (1 head (old 1))) accept)
  ((responses (number mode) ((0)) (0) (1))
    reject
    "need a static mode or comparison"
    (()))
  ((responses (number mode) ((0)) (0 1) ((+ 1 (* -1 z)) z))
    reject
    "need a static mode or comparison"
    (()))
  ((responses
     (number mode)
     ((0))
     (0 1 -1)
     ((+ 1 (* -1 (* z z)))
       (+ (* 1/2 z) (* 1/2 (* z z)))
       (+ (* -1/2 z) (* 1/2 (* z z)))))
    reject
    "need a static mode or comparison"
    (()))
  ((responses
     (number mode)
     ((0))
     (0 1 -1 2)
     ((+ 1
         (+ (* -1/2 z) (+ (* -1 (* z z)) (* 1/2 (* z (* z z))))))
       (+ z (+ (* 1/2 (* z z)) (* -1/2 (* z (* z z)))))
       (+ (* -1/3 z) (+ (* 1/2 (* z z)) (* -1/6 (* z (* z z)))))
       (+ (* -1/6 z) (* 1/6 (* z (* z z))))))
    reject
    "need a static mode or comparison"
    (()))
  ((responses (mode number) ((#f)) (0) (1))
    reject
    "query leaves mode partition"
    (()))
  ((responses (mode number) ((#t)) (0) (1))
    reject
    "query leaves mode partition"
    (()))
  ((responses (mode number) ((#t) (#f)) (0) (1))
    reject
    "nonzero polynomial residual"
    ((z)))
  ((responses (mode number) ((#f)) (0 1) ((+ 1 (* -1 z)) z))
    reject
    "query leaves mode partition"
    (()))
  ((responses (mode number) ((#t)) (0 1) ((+ 1 (* -1 z)) z))
    reject
    "query leaves mode partition"
    (()))
  ((responses
     (mode number)
     ((#t) (#f))
     (0 1)
     ((+ 1 (* -1 z)) z))
    accept))
