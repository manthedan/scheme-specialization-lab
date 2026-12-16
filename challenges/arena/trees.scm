;; A leaf is a number. Every internal vertex has two children.
((balanced-splits tree linear 48
  (begin
    (define (size t) (if (pair? t) (+ (size (car t)) (size (cdr t))) 1))
    (define (same t) (if (number? t) 0 (+ (if (= (size (car t)) (size (cdr t))) 1 0)
                                         (+ (same (car t)) (same (cdr t))))))))
 (tree-tilt tree linear 48
  (begin
    (define (total t) (if (number? t) t (+ (total (car t)) (total (cdr t)))))
    (define (tilt t)
      (if (number? t) 0
          (let ((d (- (total (car t)) (total (cdr t)))))
            (+ (max d (- 0 d)) (+ (tilt (car t)) (tilt (cdr t)))))))))
 (external-path tree linear 48
  (begin
    (define (mass t) (if (number? t) t (+ (mass (car t)) (mass (cdr t)))))
    (define (depth-sum t) (if (number? t) 0 (+ (mass t) (+ (depth-sum (car t)) (depth-sum (cdr t))))))))
 (unival-subtrees tree linear 48
  (begin
    (define (hi t) (if (number? t) t (max (hi (car t)) (hi (cdr t)))))
    (define (lo t) (if (number? t) t (min (lo (car t)) (lo (cdr t)))))
    (define (uniform t)
      (if (number? t) 1 (+ (if (= (lo t) (hi t)) 1 0) (+ (uniform (car t)) (uniform (cdr t))))))))
 (deepest-leaf-sum tree linear 48
  (begin
    (define (h t) (if (number? t) 0 (+ 1 (max (h (car t)) (h (cdr t))))))
    (define (deep t)
      (if (number? t) t
          (let* ((a (car t)) (b (cdr t)) (x (h a)) (y (h b)))
            (if (< x y) (deep b) (if (< y x) (deep a) (+ (deep a) (deep b)))))))))
 (subtree-range tree linear 48
  ;; Count rooted subtrees whose leaf range is at most three.
  (begin
    (define (top t) (if (pair? t) (max (top (car t)) (top (cdr t))) t))
    (define (bottom t) (if (pair? t) (min (bottom (car t)) (bottom (cdr t))) t))
    (define (narrow t)
      (if (number? t) 1 (+ (if (<= (- (top t) (bottom t)) 3) 1 0)
                            (+ (narrow (car t)) (narrow (cdr t))))))))
 (height-violations tree linear 48
  (begin
    (define (height t) (if (number? t) 0 (+ 1 (max (height (car t)) (height (cdr t))))))
    (define (bad t)
      (if (number? t) 0
          (let ((d (- (height (car t)) (height (cdr t)))))
            (+ (if (< 1 (* d d)) 1 0) (+ (bad (car t)) (bad (cdr t)))))))))
 (max-split-product tree linear 48
  (begin
    (define (sum t) (if (number? t) t (+ (sum (car t)) (sum (cdr t)))))
    (define (profit t)
      (if (number? t) 0 (max (* (sum (car t)) (sum (cdr t))) (profit (car t)) (profit (cdr t)))))))
 (ordered-branches tree linear 48
  (begin
    (define (hi t) (if (number? t) t (max (hi (car t)) (hi (cdr t)))))
    (define (lo t) (if (number? t) t (min (lo (car t)) (lo (cdr t)))))
    (define (ordered t)
      (if (number? t) 0 (+ (if (< (hi (car t)) (lo (cdr t))) 1 0)
                            (+ (ordered (car t)) (ordered (cdr t))))))))
 (mirror-symmetry tree linear 64
  (begin
    (define (mirror a b)
      (if (number? a) (and (number? b) (= a b))
          (and (pair? b) (mirror (car a) (cdr b)) (mirror (cdr a) (car b)))))
    (define (symmetric t) (mirror t t)))))
