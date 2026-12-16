((shortest-supersequence grid square 8
  (define (scs x y)
    (cond ((null? x) (length y)) ((null? y) (length x))
          ((= (car x) (car y)) (+ 1 (scs (cdr x) (cdr y))))
          (else (+ 1 (min (scs (cdr x) y) (scs x (cdr y))))))))
 (wildcard-match wild square 8
  ;; Zero consumes any number of symbols.
  (define (fits p s)
    (cond ((null? p) (null? s))
          ((= 0 (car p)) (or (fits (cdr p) s) (and (pair? s) (fits p (cdr s)))))
          (else (and (pair? s) (= (car p) (car s)) (fits (cdr p) (cdr s)))))))
 (time-warp grid square 6
  ;; Boundary sentinel exceeds every feasible score in this suite.
  (define (warp a b)
    (cond ((null? a) (if (null? b) 0 1000000)) ((null? b) 1000000)
          (else (let ((d (- (car a) (car b))))
                  (+ (* d d) (min (warp a (cdr b)) (warp (cdr a) b) (warp (cdr a) (cdr b)))))))))
 (dot-subsequences grid square 6
  (define (dot xs ys)
    (if (or (null? xs) (null? ys)) 0
        (max (dot xs (cdr ys)) (dot (cdr xs) ys)
             (+ (* (car xs) (car ys)) (dot (cdr xs) (cdr ys)))))))
 (delannoy grid square 6
  (define (paths a b)
    (if (or (null? a) (null? b)) 1
        (+ (paths (cdr a) (cdr b)) (+ (paths (cdr a) b) (paths a (cdr b)))))))
 (disjoint-paths grid square 8
  ;; A shared head value blocks the corresponding square.
  (define (paths a b)
    (cond ((or (null? a) (null? b)) 1) ((= (car a) (car b)) 0)
          (else (+ (paths (cdr a) b) (paths a (cdr b)))))))
 (line-alignment grid square 6
  (define (score a b)
    (cond ((null? a) (- 0 (length b))) ((null? b) (- 0 (length a)))
          (else (max (- (score (cdr a) b) 1) (- (score a (cdr b)) 1)
                     (+ (if (= (car a) (car b)) 2 -3) (score (cdr a) (cdr b))))))))
 (noncrossing-near grid square 6
  (define (links xs ys)
    (if (or (null? xs) (null? ys)) 0
        (let ((d (- (car xs) (car ys))))
          (max (links (cdr xs) ys) (links xs (cdr ys))
               (if (< (* d d) 2) (+ 1 (links (cdr xs) (cdr ys))) 0))))))
 (common-block grid square 7
  (begin
    (define (prefix a b)
      (if (and (pair? a) (pair? b) (= (car a) (car b))) (+ 1 (prefix (cdr a) (cdr b))) 0))
    (define (longest a b)
      (if (or (null? a) (null? b)) 0
          (max (prefix a b) (longest a (cdr b)) (longest (cdr a) b))))))
 (zip-product grid linear 96
  (define (dot xs ys)
    (if (or (null? xs) (null? ys)) 0
        (+ (* (car xs) (car ys)) (dot (cdr xs) (cdr ys)))))))
