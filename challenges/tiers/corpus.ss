;; Only task-source crosses the boundary into discovery.
(define-record-type task
  (fields cohort tier name family profile goal n spec source))
(define difficulties '(easy medium hard))
(define (read-tier file) (read-one (format "challenges/tiers/~a.scm" file)))
(define (read-new tier)
  (let ([rows (read-tier tier)])
    (unless (= (length rows) 20) (error 'tiers "expected twenty challenges" tier))
    (map (lambda (r) (apply make-task 'new tier r)) rows)))
(define new-tasks (apply append (map read-new difficulties)))
(define old-labels (read-tier 'legacy))
(define (old-task name family profile goal n source)
  (let ([tiers (filter (lambda (r) (memq name (cdr r))) old-labels)])
    (unless (= 1 (length tiers)) (error 'tiers "missing or ambiguous difficulty" name))
    (make-task 'legacy (caar tiers) name family profile goal n #f source)))
(define (old-group group)
  (map (lambda (r) (apply old-task (car r) group (cdr r)))
       (read-one (format "challenges/arena/~a.scm" group))))
(define old-tasks
  (append
    (map (lambda (r)
           (old-task (car r) 'pilot (caddr r) (cadddr r) (list-ref r 4) (read-one (cadr r))))
         challenges)
    (apply append (map old-group '(decisions scans grids trees queries pairs order sums states beyond
                                   neighbors schedules combinations open)))))
(define all-tasks (append new-tasks old-tasks))
(unless (and (= 160 (length old-tasks) (apply + (map (lambda (r) (length (cdr r))) old-labels)))
             (equal? (map car old-labels) difficulties)
             (= 220 (length (union (map task-name all-tasks)))))
  (error 'tiers "duplicate name, extra label or wrong corpus size"))

;; Extend the arena input generators without modifying the earlier trials.
(define (task-kind t)
  (case (task-profile t) [(wild) 'grid] [(dag) 'records] [else (task-profile t)]))
(define (pilot? t) (eq? (task-family t) 'pilot))
(define (tier-args t n seed)
  (define p (task-profile t))
  (define (stream normal stress) (if (zero? seed) (list stress) (arena-args normal n seed)))
  (if (pilot? t) (challenge-args p n)
      (case p
        [(alternating) (stream 'bits (map (lambda (i) (modulo i 2)) (iota n)))]
        [(ones) (stream 'bits (make-list n 1))]
        [(zeros) (stream 'numbers (make-list n 0))]
        [(paired) (stream 'positive (map (lambda (i) (add1 (quotient i 2))) (iota n)))]
        [(brackets) (stream 'signed (make-list n 0))]
        [(losses) (stream 'signed (make-list n -1))]
        [(dag)
         ;; n edges plus n queries. Stream 0 is a long chain. Stream 1
         ;; includes repeated edges, branching, isolated vertices and joins.
         (if (zero? seed)
             (list (map (lambda (i) (cons i (add1 i))) (iota n)) (reverse (iota n)))
             (let ([u (car (arena-args 'small n seed))]
                   [v (car (arena-args 'digits n (+ 7 seed)))])
               (list (map (lambda (a b) (cons (min a b) (+ 1 (max a b)))) u v) v)))]
        [else (arena-args p n seed)])))
(define (tier-samples t)
  (define p (task-profile t))
  (define (edges xs) (append (map list xs) (map (lambda (i) (tier-args t (modulo i 6) (+ 3 i))) (iota 18))))
  (if (pilot? t) (challenge-samples p)
      (case p
        [(alternating ones) (arena-samples 'bits)]
        [(paired) (arena-samples 'positive)]
        [(zeros) (edges '((0 3 0 -2 0 5) (0 0 0) (4 3 1) (2 0 0)))]
        [(brackets) (edges '((0 0) (0 -1) (-1 1) (1 1 -1 -1) (1 0 0 -1) (0 0 0 0 0 0)))]
        [(losses) (edges '((1 1 1 1 1 1 1) (-1 1 1 1 -1 1 1 1 1 1) (1 1 1 1 1 1 1 -1)))]
        [(dag) (append '((() (0 1)) (((0 . 1) (0 . 2) (1 . 3) (2 . 3) (0 . 1)) (0 3 1 0)))
                       (map (lambda (i) (tier-args t (modulo i 6) i)) (iota 18)))]
        [else (arena-samples p)])))

;; Cases that are rare or impossible on the generic short streams.
(define (extra-samples name)
  (case name
    [(limited-exchange) '(((0 5 0 0 5)) ((1 8 0 7)) ((2 2 2 2)))]
    [(transpose-edit asymmetric-edit affine-gaps common-embeddings bounded-weaves is-subsequence zip-distance)
     '((() ()) ((1 2) (2 1)) ((1 1 1) (1 1)) ((0 1 2) (0 1 2)))]
    [(prefix-repairs) '(((-1 -1 -1)) ((2 -1 -2 3 -3)))]
    [(twice-caught collision-times) '(((5 4 5 3 2)) ((2 2 2)))]
    [(product-except-self) '(((0 1 0)) ((-3)) ((-2 2 0 4)))]
    [(tree-cameras fork-matching flip-to-sort) '((((1 . 4) . (2 . 3))) (((4 . 3) . (2 . 1))))]
    [(matching-runs hiring-threshold key-energy key-debts)
     '((((1 . 5) (1 . -7) (2 . 3) (1 . 6)) (1 1 2 3 0)))]
    [(fair-cuts) '(((1 1 2 2)) ((2 1 3 2)))]
    [(palindrome-pieces) '(((1 2 1 1 2 2)))]
    [else '()]))

;; Exhaust a finite input space for each profile in the new cohort. The
;; small alphabets give much denser coverage of ties than a random stream.
(define (from-to start stop) (map (lambda (i) (+ i start)) (iota (max 0 (- stop start)))))
(define (tiny-words alphabet n)
  (if (zero? n) '(())
      (let ([shorter (tiny-words alphabet (- n 1))])
        (cons '() (apply append (map (lambda (x) (map (lambda (w) (cons x w)) shorter)) alphabet))))))
(define (tiny-trees n)
  (if (= n 1) '(-1 1)
      (apply append
        (map (lambda (k)
               (let ([r (tiny-trees (- n k))])
                 (apply append (map (lambda (l) (map (lambda (v) (cons l v)) r)) (tiny-trees k)))))
             (from-to 1 n)))))
(define (exhaustive-samples p)
  (case p
    [(grid)
     (let ([ws (tiny-words '(0 1) 3)])
       (apply append (map (lambda (x) (map (lambda (y) (list x y)) ws)) ws)))]
    [(tree) (map list (apply append (map tiny-trees '(1 2 3 4))))]
    [(keys records dag)
     (let ([alphabet (case p
                       [(keys) '(1 2)]
                       [(records) '((1 . -2) (1 . 3) (2 . -1) (2 . 0))]
                       [(dag) '((0 . 1) (0 . 2) (1 . 2))])])
       (map (lambda (rows) (list rows '(0 1 2 1 3))) (tiny-words alphabet 3)))]
    [(bits ones alternating) (map list (tiny-words '(0 1) 5))]
    [(positive paired) (map list (tiny-words '(1 2 3) 4))]
    [(digits prices small) (map list (tiny-words '(0 1 3) 4))]
    [(brackets losses signed numbers unique zeros) (map list (tiny-words '(-1 0 1) 4))]
    [else (error 'tiers "no finite sample space" p)]))
