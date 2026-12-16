;; The third row is read even though no cell reads the second.
((define (cost a b)
   (cond ((null? a) (length b)) ((null? b) (length a))
         (else (+ (cost a (cdr b))
                  (if (and (pair? (cdr a)) (pair? (cddr a)))
                      (cost (cdr (cddr a)) (cdr b)) (car a))))))
 ;; Observe cubes every third step. The increment, seed and period vary
 ;; independently of the two benchmark programs.
 (begin
   (define (walk vs state x)
     (if (null? vs) 0
         (let ((w (+ x (- (* 2 (car vs)) 1))))
           (+ (if (= state 2) (* w (* w w)) 0)
              (walk (cdr vs) (if (= state 2) 0 (+ state 1)) w)))))
   (define (all vs) (if (null? vs) 0 (+ (walk vs 0 1/2) (all (cdr vs))))))
 ;; A phase changes but no observation distinguishes its two states.
 (begin
   (define (go vs flag x)
     (if (null? vs) 0
         (let ((y (+ x (car vs))))
           (+ (if flag y y) (go (cdr vs) (not flag) y)))))
   (define (answer vs) (if (null? vs) 0 (+ (go vs #t 0) (answer (cdr vs))))))
 ;; Reward can change sign. A fixed initial score caps each slice.
 (begin
   (define (visit xs h age)
     (if (null? xs) 0
         (let ((k (max h (- (car xs) 2))))
           (+ (+ (* k age) (* k k)) (visit (cdr xs) k (+ 1 age))))))
   (define (measure xs)
     (if (null? xs) 0 (+ (visit xs -3/2 -2) (measure (cdr xs))))))
 ;; Add an offset and change both opposing recurrences.
 (begin
   (define (hi vs)
     (if (null? (cdr vs)) (car vs) (max (car vs) (hi (cdr vs)))))
   (define (tally vs prev)
     (if (null? vs) 0
         (+ (if (< (hi vs) (+ prev 1/2)) 2 -1)
            (tally (cdr vs) (min prev (car vs))))))
   (define (count vs) (if (null? vs) 0 (tally (cdr vs) (car vs)))))
 ;; Same read distances as the runtime maximum, different reduction.
 (begin
   (define (empty xs) (if (null? xs) xs (empty (cdr xs))))
   (define (total xs w)
     (if (= w 0) 0 (+ (car xs) (total (cdr xs) (- w 1)))))
   (define (each xs width left)
     (if (= left 0) (empty xs)
         (cons (total xs width) (each (cdr xs) width (- left 1)))))
   (define (windows xs k)
     (if (or (< k 1) (< (length xs) k)) (empty xs)
         (each xs k (+ 1 (- (length xs) k)))))))
