;; Backward closure over "can a future execution reach the goal?".
;; A fact is (mask . word). Prefixing a symbol takes its preimage.
;; Every call below, including worklist management, runs in the guest.
(lambda (machine)
  (lambda (prune)
    (lambda (limit)
      (let ((ops (cdr machine))
            (seed (cons (car machine) '()))
            (pre
             (rec visit (rows)
               (lambda (goal)
                 (if (null? rows) 0
                     (let ((out (cdr (car rows))))
                       (+ (if (= (bits-or out goal) (+ out goal)) 0 1)
                          (* 2 (visit (cdr rows) goal))))))))
            ;; A union can use only masks contained in its target.
            ;; Ignore an exact match when testing a fact for retirement.
            (cover
             (rec loop (facts)
               (lambda (target)
                 (lambda (skip)
                   (if (null? facts) 0
                       (let ((m (car (car facts)))
                             (others (loop (cdr facts) target skip)))
                         (if (if skip (= m target) #f) others
                             (if (= (bits-or m target) target)
                                 (bits-or others m) others))))))))
            (present
             (rec loop (facts)
               (lambda (m)
                 (if (null? facts) #f
                     (if (= (car (car facts)) m) #t (loop (cdr facts) m))))))
            (reverse-list (rec rev (xs)
                            (lambda (out) (if (null? xs) out (rev (cdr xs) (cons (car xs) out))))))
            (remove-redundant
             (lambda (all)
               (rec keep (xs)
                 (if (null? xs) '()
                     (let ((m (car (car xs))) (tail (keep (cdr xs))))
                       (if (= m (cover all m #t)) tail (cons (car xs) tail)))))))
            ;; Pending work is a reverse list. Count accepted facts,
            ;; not just surviving ones, against the resource bound.
            (search
             (rec bfs (queue)
               (lambda (pending)
                 (lambda (facts)
                   (lambda (count)
                     (if (null? queue)
                         (if (null? pending)
                             (cons count (reverse-list
                                           (if prune ((remove-redundant facts) facts) facts) '()))
                             (bfs (reverse-list pending '()) '() facts count))
                         (let ((node (car queue)))
                           ((rec expand (remaining)
                              (lambda (later)
                                (lambda (seen)
                                  (lambda (n)
                                    (if (null? remaining)
                                        (bfs (cdr queue) later seen n)
                                        (let ((op (car remaining))
                                              (m (pre (cdr op) (car node))))
                                          (if (if prune (= m (cover seen m #f)) (present seen m))
                                              (expand (cdr remaining) later seen n)
                                              (if (< n limit)
                                                  (let ((entry (cons m (cons (car op) (cdr node)))))
                                                    (expand (cdr remaining) (cons entry later)
                                                            (cons entry seen) (+ n 1)))
                                                  ;; A speculative seed can be abandoned.
                                                  ;; Never use a partial basis for lowering.
                                                  (if (eq? prune 'probe) (cons n #f)
                                                      (fail 'fact-limit))))))))))
                            ops pending facts count)))))))))
        (let ((initial (cons seed '())))
          (search initial '() initial 1))))))
