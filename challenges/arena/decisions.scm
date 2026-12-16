;; name, input family, growth goal, shared comparison size, source.
((decode-digits digits linear 15
  (define (ways ds)
    (cond ((null? ds) 1) ((zero? (car ds)) 0) ((null? (cdr ds)) 1)
          ((<= (+ (* 10 (car ds)) (cadr ds)) 26) (+ (ways (cdr ds)) (ways (cddr ds))))
          (else (ways (cdr ds))))))
 (frog-energy prices linear 15
  (define (energy hs)
    (if (or (null? hs) (null? (cdr hs))) 0
        (let* ((x (car hs)) (y (cadr hs))
               (one (+ (max (- x y) (- y x)) (energy (cdr hs)))))
          (if (null? (cddr hs)) one
              (let ((z (car (cddr hs)))) (min one (+ (max (- x z) (- z x)) (energy (cddr hs))))))))))
 (take-ends-of-pair numbers linear 15
  ;; Choose disjoint neighboring pairs and collect their products.
  (define (profit xs)
    (if (or (null? xs) (null? (cdr xs))) 0
        (max (profit (cdr xs)) (+ (* (car xs) (cadr xs)) (profit (cddr xs)))))))
 (spaced-donations positive linear 17
  (define (collect xs)
    (cond ((null? xs) 0)
          ((or (null? (cdr xs)) (null? (cddr xs))) (max (car xs) (collect (cdr xs))))
          (else (max (collect (cdr xs)) (+ (car xs) (collect (cdr (cddr xs)))))))))
 (tilings-with-holes bits linear 15
  ;; Ones are blocked. Place single tiles or horizontal dominoes.
  (define (tile xs)
    (cond ((null? xs) 1) ((= 1 (car xs)) (tile (cdr xs)))
          ((or (null? (cdr xs)) (= 1 (cadr xs))) (tile (cdr xs)))
          (else (+ (tile (cdr xs)) (tile (cddr xs)))))))
 (ticket-cover prices linear 13
  ;; Cover each day at its posted price or buy a three-day pass for 5.
  (define (fare xs)
    (if (null? xs) 0
        (min (+ (car xs) (fare (cdr xs)))
             (+ 5 (if (or (null? (cdr xs)) (null? (cddr xs))) 0 (fare (cdr (cddr xs)))))))))
 (stone-game-front numbers linear 14
  ;; Alternating players take one or two. Return the score difference.
  (define (lead xs)
    (cond ((null? xs) 0) ((null? (cdr xs)) (car xs))
          (else (max (- (car xs) (lead (cdr xs))) (- (+ (car xs) (cadr xs)) (lead (cddr xs))))))))
 (segment-products positive linear 14
  ;; Maximum product of block sums, with blocks of length one or two.
  (define (best xs)
    (cond ((null? xs) 1) ((null? (cdr xs)) (car xs))
          (else (max (* (car xs) (best (cdr xs))) (* (+ (car xs) (cadr xs)) (best (cddr xs))))))))
 (split-into-triples numbers linear 15
  ;; Count partitions into equal pairs or consecutive triples.
  (define (splits xs)
    (if (null? xs) 1
        (if (null? (cdr xs)) 0
            (+ (if (= (car xs) (cadr xs)) (splits (cddr xs)) 0)
               (if (and (pair? (cddr xs)) (= (+ (car xs) 1) (cadr xs))
                        (= (+ (cadr xs) 1) (car (cddr xs))))
                   (splits (cdr (cddr xs))) 0))))))
 (meal-bundles prices linear 12
  ;; A bundle of up to three costs the largest posted price plus one.
  (define (pay xs)
    (cond ((null? xs) 0) ((null? (cdr xs)) (+ 1 (car xs)))
          (else (let ((x (car xs)) (y (cadr xs)))
                  (+ 1 (min (+ x (pay (cdr xs))) (+ (max x y) (pay (cddr xs)))
                            (if (null? (cddr xs)) (max x y)
                                (+ (max x y (car (cddr xs))) (pay (cdr (cddr xs)))))))))))))
