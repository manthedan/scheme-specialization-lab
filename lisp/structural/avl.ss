;; A persistent map for sparse deviations. Empty children are #f. Every
;; constructor computes height and size from the two immutable children.
(define (avl-h t) (if t (vector-ref t 0) 0))
(define (avl-n t) (if t (vector-ref t 1) 0))
(define (avl-k t) (vector-ref t 2))
(define (avl-v t) (vector-ref t 3))
(define (avl-l t) (vector-ref t 4))
(define (avl-r t) (vector-ref t 5))
;; With zero as the empty aggregate, the maximum includes the option
;; to choose nothing. Rebuilding a rotated node fixes both aggregates.
(define (avl-sum t) (if t (vector-ref t 6) 0))
(define (avl-peak t) (if t (vector-ref t 7) 0))
(define (avl-node k v l r)
  (collection-work! 8)
  (vector (+ 1 (max (avl-h l) (avl-h r))) (+ 1 (avl-n l) (avl-n r)) k v l r
          (+ v (avl-sum l) (avl-sum r)) (max v (avl-peak l) (avl-peak r))))
(define (avl-with t l r) (avl-node (avl-k t) (avl-v t) l r))
(define (avl-right t)
  (let ([l (avl-l t)]) (avl-with l (avl-l l) (avl-with t (avl-r l) (avl-r t)))))
(define (avl-left t)
  (let ([r (avl-r t)]) (avl-with r (avl-with t (avl-l t) (avl-l r)) (avl-r r))))
(define (avl-balance t)
  (let* ([l (avl-l t)] [r (avl-r t)] [d (- (avl-h l) (avl-h r))])
    (cond [(> d 1)
           (avl-right (if (> (avl-h (avl-r l)) (avl-h (avl-l l)))
                          (avl-with t (avl-left l) r) t))]
          [(< d -1)
           (avl-left (if (> (avl-h (avl-l r)) (avl-h (avl-r r)))
                         (avl-with t l (avl-right r)) t))]
          [else t])))
(define (avl-put t k v)
  (collection-work! 1)
  (cond [(not t) (avl-node k v #f #f)]
        [(= k (avl-k t)) (avl-node k v (avl-l t) (avl-r t))]
        [(< k (avl-k t)) (avl-balance (avl-with t (avl-put (avl-l t) k v) (avl-r t)))]
        [else (avl-balance (avl-with t (avl-l t) (avl-put (avl-r t) k v)))]))
(define on-index-probe (make-parameter (lambda (k) (void))))
(define (avl-get t k)
  (collection-work! 1)
  (if (not t) 0
      (begin
        ((on-index-probe) (avl-k t))
        (cond [(= k (avl-k t)) (avl-v t)]
              [(< k (avl-k t)) (avl-get (avl-l t) k)]
              [else (avl-get (avl-r t) k)]))))

;; A strict half-line includes one complete subtree at each matching
;; node. Only the subtree straddling the threshold needs further work.
(define (avl-range t k below? combine aggregate)
  (collection-work! 1)
  (if (not t) 0
      (let ([near (if below? (avl-l t) (avl-r t))]
            [far (if below? (avl-r t) (avl-l t))])
        (if ((if below? < >) (avl-k t) k)
            (combine (aggregate near) (avl-v t) (avl-range far k below? combine aggregate))
            (avl-range near k below? combine aggregate)))))
(define (ordered-operation op table k v)
  (unless (and (guest-kind? table 'ordered) (rational? k) (exact? k))
    (error op "expected an ordered map and an exact rational key" table k))
  (let ([t (vector-ref table 1)])
    (case op
      [(ordered-add ordered-raise)
       (unless (and (rational? v) (exact? v)) (error op "expected an exact rational" v))
       (vector 'ordered (avl-put t k ((if (eq? op 'ordered-add) + max) v (avl-get t k))))]
      [else
       (let ([sum? (memq op '(sum-below sum-above))])
         (avl-range t k (memq op '(sum-below peak-below))
                    (if sum? + max) (if sum? avl-sum avl-peak)))])))
