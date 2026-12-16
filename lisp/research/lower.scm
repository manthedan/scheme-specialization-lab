;; Turn the learned backward predicates into another forward machine.
;; Each target predicate observes a union of source predicates. Transpose
;; those dependencies into one row per source, in the original format.
(lambda (machine)
  (lambda (facts)
    (let ((pre (rec visit (rows)
                 (lambda (goal)
                   (if (null? rows) 0
                       (let ((out (cdr (car rows))))
                         (+ (if (= (bits-or out goal) (+ out goal)) 0 1)
                            (* 2 (visit (cdr rows) goal))))))))
          (encode
           (rec encode (xs)
             (lambda (target)
               (if (null? xs) 0
                   (let ((m (car (car xs))))
                     (+ (if (= (bits-or m target) target) 1 0)
                        (* 2 (encode (cdr xs) target))))))))
          (dependencies
           (rec deps (xs)
             (lambda (rows)
               (if (null? xs) '()
                   (cons (encode facts (pre rows (car (car xs)))) (deps (cdr xs) rows))))))
          (column
           (rec pack (masks)
             (lambda (i)
               (if (null? masks) 0
                   (+ (if (bit-member? (car masks) i) 1 0) (* 2 (pack (cdr masks) i)))))))
          (transpose
           (lambda (masks)
             (rec rows (xs)
               (lambda (i)
                 (if (null? xs) '()
                     (cons (cons i (column masks i)) (rows (cdr xs) (+ i 1))))))))
          (build
           (rec instructions (ops)
             (if (null? ops) '()
                 (let ((op (car ops)) (masks (dependencies facts (cdr op))))
                   (cons (cons (car op) ((transpose masks) facts 0))
                         (instructions (cdr ops)))))))
          (basis (rec collect (xs)
                   (if (null? xs) '() (cons (car (car xs)) (collect (cdr xs)))))))
      ;; First component maps each original atom to a learned bit mask.
      ;; Second component is the machine, ready to feed back to learn.
      (cons ((transpose (basis facts)) (cdr (car (cdr machine))) 0)
            (cons (encode facts (car machine)) (build (cdr machine)))))))
