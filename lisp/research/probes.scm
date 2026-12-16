;; Prefer structural predicates from the relation alone. All arithmetic is on
;; natural-number masks. Intersection is a + b - (a OR b).
(lambda (machine)
  (let ((ops (cdr machine))
        (intersect (lambda (a) (lambda (b) (- (+ a b) (bits-or a b)))))
        (low (lambda (m) (if (= m 0) 0 (- m (intersect m (- m 1))))))
        ;; Scan each output set twice, once in each direction. A row
        ;; has a shared successor iff it meets its prefix or its suffix.
        ;; Return (suffix-union shared-sources first-shared-target
        ;;         branching-sources dead-sources universe).
        (scan
         (rec visit (rows)
           (lambda (prefix)
             (if (null? rows) '(0 0 0 0 0 0)
                 (let ((out (cdr (car rows)))
                       (tail (visit (cdr rows) (bits-or prefix out)))
                       (common (intersect out (bits-or prefix (car tail))))
                       (more (cdr (cdr (cdr tail)))))
                   (list (bits-or out (car tail))
                         (+ (if (= 0 common) 0 1) (* 2 (cadr tail)))
                         (if (= common 0) (caddr tail) (low common))
                         (+ (if (= out (low out)) 0 1) (* 2 (car more)))
                         (+ (if (= out 0) 1 0) (* 2 (cadr more)))
                         (+ 1 (* 2 (caddr more)))))))))
        (pre
         (rec sources (rows)
           (lambda (chosen)
             (if (null? rows) 0
                 (+ (if (= 0 (intersect chosen (cdr (car rows)))) 0 1)
                    (* 2 (sources (cdr rows) chosen)))))))
        (collect
         (rec inspect (xs)
           (if (null? xs) '()
               (let ((op (car xs)) (rows (cdr op))
                     (r (scan rows 0)) (rest (cdr (cdr (cdr r))))
                     (shared (cadr r)) (target (caddr r))
                     (add (lambda (kind)
                            (lambda (mask)
                              (lambda (tail)
                                (if (= mask 0) tail
                                    (if (= mask (caddr rest)) tail
                                        (cons (list kind (car op) mask) tail)))))))
                     (fiber (if (= target 0) 0 (pre rows target))))
                 ;; If all sources collide, try one inverse image
                 ;; before probing branching. Otherwise prefer a
                 ;; nonuniform choice of successors, then collisions.
                 (let ((tail (add 'dead (cadr rest) (inspect (cdr xs)))))
                   (if (= shared (caddr rest))
                       (add 'fiber fiber (add 'branch (car rest) tail))
                       (add 'branch (car rest) (add 'shared shared (add 'fiber fiber tail)))))))))
        ;; Permutations have no shared successors. Probe a boundary of
        ;; the goal instead, where an instruction makes the test false.
        (boundary
         (rec inspect (xs)
           (if (null? xs) '()
               (let ((g (car machine)) (op (car xs)) (rest (inspect (cdr xs)))
                     (lost (- g (intersect g (pre (cdr op) g)))))
                 (if (= lost 0) rest (cons (list 'boundary (car op) lost) rest))))))
        (seeds (collect ops)))
    (if (null? seeds) (boundary ops) seeds)))
