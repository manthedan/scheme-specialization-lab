;; Exchangeability is a property of the equations, not a guess from
;; samples. A transposition must preserve the observation and conjugate
;; the SET of alternatives in every input case back into itself.
(define (branch-symmetry? model i j)
  (let* ([vars (branch-model-vars model)] [u (list-ref vars i)] [v (list-ref vars j)])
    (define (swap x) (cond [(eq? x u) v] [(eq? x v) u] [else x]))
    (define (rename p)
      (list-sort (lambda (a b) (mono<? (car a) (car b)))
        (map (lambda (t) (cons (list-sort indeterminate<? (map swap (car t))) (cdr t))) p)))
    (define (conjugate row)
      (let ([a (list-ref row i)] [b (list-ref row j)])
        (map (lambda (x p) (rename (cond [(eq? x u) b] [(eq? x v) a] [else p]))) vars row)))
    (and (equal? (rename (branch-model-goal model)) (branch-model-goal model))
         (for-all (lambda (paths) (for-all (lambda (row) (member (conjugate row) paths)) paths))
                  (branch-leaves (branch-model-tree model))))))
(define (branch-groups model)
  (let loop ([remaining (iota (length (branch-model-vars model)))] [out '()])
    (if (null? remaining) (reverse out)
        (let ([i (car remaining)])
          (let-values ([(yes no) (partition (lambda (j) (branch-symmetry? model i j)) (cdr remaining))])
            (loop no (if (null? yes) out (cons (cons i yes) out))))))))
(define (valid-groups? model groups)
  (let ([xs (apply append groups)])
    (and (= (length xs) (length (union xs)))
         (for-all (lambda (i) (and (fixnum? i) (<= 0 i) (< i (length (branch-model-vars model))))) xs)
         (for-all (lambda (group)
                    (for-all (lambda (j) (branch-symmetry? model (car group) j)) (cdr group)))
                  groups))))
;; One representative per orbit of complete monomials. Never identify
;; individual factors before multiplying them. Two distinct requirements
;; in a single group must still consume two different coordinates.
(define (orbit-representative groups mask)
  (fold-left
    (lambda (s group)
      (let* ([all (fold-left (lambda (n i) (bitwise-ior n (singleton i))) 0 group)]
             [k (bitwise-bit-count (bitwise-and all s))])
        (fold-left (lambda (n i) (bitwise-ior n (singleton i)))
                   (bitwise-and s (bitwise-not all)) (list-head group k))))
    mask groups))
