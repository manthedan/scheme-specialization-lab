;; Shared test oracle and generators. Loaded only by the two test drivers.
(define (raises? thunk) (guard (e [else #t]) (thunk) #f))
(define (masks n) (iota (singleton n)))
(define (points s n) (filter (lambda (i) (bitwise-bit-set? s i)) (iota n)))
(define (pack xs) (fold-left (lambda (n i) (bitwise-ior n (singleton i))) 0 xs))

;; A separate concrete path interpreter. Work with lists of actual
;; points. For a star, explore one newly reached point at a time.
(define (reference m start block)
  (define (run xs code)
    (fold-left
      (lambda (current op)
        (cond
          [(symbol? op)
           (let ([rows (cdr (assq op (cdr m)))])
             (apply union (map (lambda (i) (points (cdr (assv i rows)) (atoms m))) current)))]
          [(eq? 'either (car op)) (union (run current (cadr op)) (run current (caddr op)))]
          [else
           (let visit ([pending current] [seen current])
             (if (null? pending) seen
                 (let ([extra (filter (lambda (i) (not (memv i seen)))
                                      (run (list (car pending)) (cadr op)))])
                   (visit (append (cdr pending) extra) (append extra seen)))))]))
      xs code))
  (pack (run (points start (atoms m)) block)))

(define (tiny op index)
  (list op (cons 0 (modulo index 4)) (cons 1 (quotient index 4))))
;; Scramble all atom numbers, rename all instructions and reverse the
;; order of alphabet traversal. The learner only sees opaque relations.
(define (scramble m)
  (define n (atoms m))
  (define (perm i) (modulo (+ (* 13 i) 7) n))
  (define (remap s) (pack (map perm (points s n))))
  (cons (remap (car m))
        (map (lambda (op name)
               (cons name (list-sort (lambda (a b) (< (car a) (car b)))
                              (map (lambda (r) (cons (perm (car r)) (remap (cdr r)))) (cdr op)))))
             (reverse (cdr m)) '(x y z))))
