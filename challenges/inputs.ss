;; Both size sweeps use prefixes of deterministic streams. Sweep 0
;; stresses length or key diversity. Sweep 1 adds ties and branch changes.
(define (arena-args profile n seed)
  (define (stream base span)
    (let loop ([i n] [x (+ 314159 (* seed 7919))] [acc '()])
      (if (zero? i) (reverse acc)
          (let ([y (modulo (* x 48271) 2147483647)])
            (loop (- i 1) y (cons (+ base (modulo y span)) acc))))))
  (define (tree xs)
    (if (null? (cdr xs)) (car xs)
        (let ([m (quotient (length xs) 2)])
          (cons (tree (list-head xs m)) (tree (list-tail xs m))))))
  (define stress? (= seed 0))
  (define idx (iota n))
  (define (seq xs base span) (if stress? xs (stream base span)))
  (case profile
    [(tree) (list (if stress? (fold-right cons 1 (stream -5 11)) (tree (cons 2 (stream -7 15)))))]
    [(keys records)
     (let ([ks (seq idx 0 11)] [qs (seq (reverse idx) -2 15)])
       (list (if (eq? profile 'keys) ks (map cons ks (stream -9 20))) qs))]
    [(grid wild)
     (list (seq (make-list n (if (eq? profile 'wild) 0 1)) 0 4)
           (if stress? (make-list n 2)
               (reverse (stream 0 4))))]
    [(positive) (list (seq (map add1 idx) 1 14))]
    [(descending) (list (seq (reverse (map add1 idx)) 1 14))]
    [(unique) (list (seq (map (lambda (x) (+ 10 x)) idx) -5 15))]
    [(numbers) (list (seq (map (lambda (x) (- 64 x)) idx) -7 15))]
    [(bits) (list (seq (make-list n 0) 0 2))]
    [(digits) (list (seq (make-list n 1) 0 10))]
    [(small) (list (seq (make-list n 1) 0 5))]
    [(signed) (list (seq (make-list n 1) -1 3))]
    [(prices) (list (seq (map (lambda (i) (modulo i 2)) idx) 0 20))]
    [else (error 'arena "unknown profile" profile)]))
(define (arena-samples profile)
  (append
    (case profile
      [(tree) (map list '(0 -1 (1 . 2) ((4 . -7) . 8) ((-1 . -1) . (-1 . -1))))]
      [(grid wild) (list '(() (1 2)) '((1 2) ()) '((1) (1 2 1)) '((1 2 1) (1)) '((0 1 0) (2 1)))]
      [(keys) '((() (1 2)) ((2 2 1) (2 3 1 2)))]
      [(records) '((() (1 2)) (((1 . -3) (1 . 2) (2 . 0)) (1 2 0 1)))]
      [(positive descending) (map list '((1 1 1) (2 1 2 3) (4 3 2 1) (1 3 2 4 4)))]
      [(numbers unique) (map list '((-1 0 1) (3 3 3) (0 0) (1 4 5) (4 1 -2 0 7)))]
      [(bits) (map list '((1) (1 0 1 1) (1 1 1) (0 0 1 0)))]
      [(signed) (map list '((-1) (1 -1) (-1 0 1 1) (0 0 0)))]
      [else (map list '((0) (1 2 1) (0 0 0) (1 1 2 3 4)))])
    (map (lambda (i) (arena-args profile (modulo i 6) (+ 3 i))) (iota 18))))
