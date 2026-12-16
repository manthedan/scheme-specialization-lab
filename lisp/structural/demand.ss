;; How many recursive reads can be forced by ONE evaluation of a cell?
;; Strict operators need every argument. A conditional needs its test
;; and only one arm. Count occurrences, not unique offsets: duplicating
;; the same recursive call without sharing could cause exponential work.
(define (grid-demand e)
  (cond [(not (pair? e)) 0]
        [(eq? (car e) 'read) 1]
        [(eq? (car e) 'if)
         (+ (grid-demand (cadr e)) (max (grid-demand (caddr e)) (grid-demand (cadddr e))))]
        [else (apply + (map grid-demand (cdr e)))]))

(define (grid-demands p) (map grid-demand (vector-ref p 2)))
(define (grid-schedule p)
  (cond [(grid-diagonal? p) 'diagonal] ; existing scalar loop shares even repeated reads
        [(for-all (lambda (n) (<= n 1)) (grid-demands p)) 'single-path]
        [else 'rectangle]))

;; Every read strictly decreases the sum of remaining lengths (grid-cases).
;; A bound of one in all four cases therefore implies at most m+n+1
;; cells. Keep non-tail operations on the normal continuation stack.
;;
;; Guest lists: nest the two loops. A step that preserves the outer
;; suffix stays in the inner loop, reusing the outer emptiness test.
;; Leave the head projection at its use site (it may never be needed).
;; Only carry a length when an equation actually observes it.
(define (grid-path-program p)
  (define flip? (not (member '(0 1) (grid-dependencies p))))
  (define (observed? var) (exists (lambda (e) (index-occurs? var e)) (vector-ref p 2)))
  (define rows? (observed? (if flip? 'j 'i)))
  (define cols? (observed? (if flip? 'i 'j)))
  (define (cursor name suffix len needed? body)
    `(rec ,name (,suffix) ,(if needed? `(lambda (,len) ,body) body)))
  (define (step f xs n needed? advance?)
    (let ([next (if advance? `(cdr ,xs) xs)])
      (if needed? `(,f ,next ,(if advance? `(- ,n 1) n)) `(,f ,next))))
  (define (fetch dr dc)
    (step (if (zero? dr) 'inner (step 'outer 'xs 'i rows? #t))
          'ys 'j cols? (positive? dc)))
  (define (inner live?)
    (define (cell col?)
      (grid-render p flip? live? col? '((car xs) (car ys) i j) fetch))
    (let ([empty (cell #f)] [full (cell #t)])
      (cursor 'inner 'ys 'j cols?
              (if (equal? empty full) full `(if (null? ys) ,empty ,full)))))
  (define outer (cursor 'outer 'xs 'i rows? `(if (null? xs) ,(inner #f) ,(inner #t))))
  (define a (if flip? 'b 'a))
  (define b (if flip? 'a 'b))
  (define call (step (step outer a `(size ,a) rows? #f) b `(size ,b) cols? #f))
  (cond [(or rows? cols?)
         `(lambda (a) (lambda (b)
            (let ((size (rec len (zs) (if (null? zs) 0 (+ 1 (len (cdr zs))))))) ,call)))]
        [flip? `(lambda (a) (lambda (b) ,call))]
        [else outer]))

;; Native vectors: the two forward cursors also give remaining lengths
;; in constant time. Render the same equations, including recursive axes.
(define (grid-path-scheme p)
  (define (cell a? b?)
    (grid-render p #f a? b? '((vector-ref a r) (vector-ref b c) (- m r) (- n c))
      (lambda (dr dc)
        `(walk ,(if (zero? dr) 'r '(+ r 1)) ,(if (zero? dc) 'c '(+ c 1))))))
  `(lambda (a b)
     (let ((m (vector-length a)) (n (vector-length b)))
       (let walk ((r 0) (c 0))
         (if (= r m)
             (if (= c n) ,(cell #f #f) ,(cell #f #t))
             (if (= c n) ,(cell #t #f) ,(cell #t #t)))))))
