;; Synchronized deterministic readers. Work on the disjoint union of
;; their state spaces, never the Cartesian product. Each vector slot is
;; the list of successors for the same alphabet, in the same order.
(define (synchronized-tables left right)
  (define alphabet (shared-alphabet left right))
  (define (table p offset)
    (let ([columns (map (lambda (x) (input-column p x)) alphabet)])
      (map (lambda (q)
             (map (lambda (col) (+ offset (input-move p q col))) columns))
           (iota (finite-state-count p)))))
  (list->vector (append (table left 0) (table right (finite-state-count left)))))

;; Infer the finest equivalence preserved by synchronized steps that
;; equates the initial states. Only a successful merge queues more work.
(define (learn-synchrony table start other)
  (define ids (iota (vector-length table)))
  (define parents (list->vector ids))
  (define (root i)
    (let ([j (vector-ref parents i)])
      (if (= i j) i
          (let ([r (root j)]) (vector-set! parents i r) r))))
  (let loop ([todo (list (cons start other))])
    (if (null? todo)
        (let ([names (make-eqv-hashtable)])
          (map (lambda (i)
                 (let ([r (root i)])
                   (or (hashtable-ref names r #f)
                       (let ([k (hashtable-size names)]) (hashtable-set! names r k) k)))) ids))
        (let ([a (root (caar todo))] [b (root (cdar todo))])
          (if (= a b) (loop (cdr todo))
              (begin
                (vector-set! parents b a)
                (loop (append (map cons (vector-ref table a) (vector-ref table b)) (cdr todo)))))))))

;; The certificate is just one label per original state. Check its
;; induction step *before* forgetting the identity of a character.
;; An accepting label on both sides indicates a possible collision.
(define (synchrony-machine left right table labels)
  (define offset (finite-state-count left))
  (define n (vector-length table))
  (define k (+ 1 (apply max labels)))
  (define names (list->vector labels))
  (define (label i) (vector-ref names i))
  (define (accepting p base)
    (fold-left (lambda (mask i)
                 (if (vector-ref (finite-answers p) i)
                     (bitwise-ior mask (singleton (label (+ base i)))) mask))
               0 (iota (finite-state-count p))))
  (meta-demand (and (= n (length labels)) (<= 1 k n)
                    (for-all (lambda (i) (and (fixnum? i) (<= 0 i))) labels)
                    (= (label (car (summary-empty left)))
                       (label (+ offset (car (summary-empty right)))))) 'initial-labels)
  (let ([moves (make-vector k #f)])
    (do ([i 0 (+ i 1)]) ((= i n))
      (let* ([j (label i)] [out (map label (vector-ref table i))] [prior (vector-ref moves j)])
        (meta-demand (or (not prior) (equal? prior out)) 'inconsistent-labels)
        (vector-set! moves j out)))
    (meta-demand (for-all pair? (vector->list moves)) 'unused-label)
    (list (bitwise-and (accepting left 0) (accepting right offset))
          (cons 'read (map (lambda (i)
                             (cons i (apply bitwise-ior (map singleton (vector-ref moves i)))))
                           (iota k))))))

(define arbitrary-input '((repeat (read))))
(define-record-type separation (fields labels reached work))
(define (checked-exclusion? m start mask)
  (and (in-mask? mask (atoms m)) (not (possible? (car m) mask))
       (check-closure (map cdr (cdadr m)) start mask)))
(define (verified-separation? left right p)
  (guard (ex [else #f])
    (let* ([labels (separation-labels p)] [table (synchronized-tables left right)]
           [m (synchrony-machine left right table labels)]
           [start (singleton (list-ref labels (car (summary-empty left))))])
      (checked-exclusion? m start (separation-reached p)))))

;; Failure here means "unknown". The full product can still decide.
(define (separate-readers left right budget)
  (let* ([table (synchronized-tables left right)]
         [a (car (summary-empty left))] [b (+ (finite-state-count left) (car (summary-empty right)))]
         [labels (learn-synchrony table a b)] [m (synchrony-machine left right table labels)]
         [start (singleton (list-ref labels a))]
         [r (cold-analysis m arbitrary-input start budget)])
    (and (checked-exclusion? m start (attempt-value r))
         (make-separation labels (attempt-value r) (attempt-work r)))))
