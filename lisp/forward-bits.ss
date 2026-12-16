;; The same preimage calculation as discover-forward, with no enumeration
;; of subsets. Slot q means "this prefix followed by suffix class q accepts".
;; An incoming character copies slot delta(q, character) to slot q. Prove
;; invariant slots constant, then keep only the remaining bits.
(define-record-type bit-forward (fields layout cuts initial rows output))
(define (bit-layout p)
  (let* ([answers (finite-answers p)] [n (finite-state-count p)]
         [constant (make-vector n #t)] [next 0] [layout (make-vector n)])
    (let loop ()
      (let ([changed #f])
        (do ([q 0 (+ q 1)]) ((= q n))
          (when (and (vector-ref constant q)
                     (exists (lambda (d)
                               (or (not (vector-ref constant d))
                                   (not (eq? (vector-ref answers d) (vector-ref answers q)))))
                             (vector-ref (finite-moves p) q)))
            (vector-set! constant q #f)
            (set! changed #t)))
        (when changed (loop))))
    ;; The earliest suffix classes tend to read later ones. Number
    ;; backwards so common copies can share a masked left shift.
    (do ([q (- n 1) (- q 1)]) ((negative? q) layout)
      (if (vector-ref constant q)
          (vector-set! layout q (vector-ref answers q))
          (begin (vector-set! layout q next) (set! next (+ 1 next)))))))

;; Each entry denotes a constant or a single slot. Equality of these
;; selectors proves the simulation for *all* valuations of the live bits.
(define (verified-bit-forward? p f)
  (guard (ex [else #f])
    (let* ([layout (bit-forward-layout f)] [rows (bit-forward-rows f)]
           [k (vector-length rows)] [slot (lambda (q) (vector-ref layout q))])
      (and (verified-finite-updates? p)
           (= (vector-length layout) (finite-state-count p))
           (equal? (sort < (filter integer? (vector->list layout))) (iota k))
           (equal? (bit-forward-cuts f) (finite-cuts p))
           (in-mask? (bit-forward-initial f) k)
           (equal? (bit-forward-output f) (slot (car (summary-empty p))))
           (for-all
             (lambda (q)
               (let* ([i (slot q)] [out (vector-ref (finite-answers p) q)]
                      [expected (map slot (vector-ref (finite-moves p) q))])
                 (if (boolean? i)
                     (and (eq? i out) (for-all (lambda (v) (eq? v i)) expected))
                     (and (eq? out (bitwise-bit-set? (bit-forward-initial f) i))
                          (equal? expected (vector-ref rows i))))))
             (iota (finite-state-count p)))))))

(define (discover-bit-forward p)
  (let* ([layout (bit-layout p)] [slot (lambda (q) (vector-ref layout q))]
         [live (filter (lambda (q) (integer? (slot q))) (reverse (iota (finite-state-count p))))]
         [seed (fold-left (lambda (m q) (if (vector-ref (finite-answers p) q)
                                            (+ m (singleton (slot q))) m)) 0 live)]
         [rows (map (lambda (q) (map slot (vector-ref (finite-moves p) q))) live)]
         [f (make-bit-forward layout (finite-cuts p) seed (list->vector rows)
                              (slot (car (summary-empty p))))])
    (unless (verified-bit-forward? p f) (error 'discover-bit-forward "invalid bit simulation"))
    f))

(define (bit-forward-ref i)
  (if (boolean? i) i `(bit-member? s0 ,i)))
(define (bit-forward-step f)
  ;; Group copies by displacement across all input cells. Destinations
  ;; are disjoint, so adding the masked terms cannot produce a carry.
  (define shifts '())
  (define terms '())
  (define (emit! row i)
    (let ([src (car row)])
      (if (and (integer? src) (<= src i) (for-all (lambda (x) (eqv? x src)) row))
          (let* ([delta (- i src)] [old (assv delta shifts)])
            (set! shifts (cons (cons delta (+ (singleton i) (if old (cdr old) 0)))
                               (remq old shifts))))
          (let ([encode (lambda (j)
                          (cond [(boolean? j) (if j (singleton i) 0)]
                                [else `(if ,(bit-forward-ref j) ,(singleton i) 0)]))])
            (set! terms (cons (cell-select (bit-forward-cuts f) (map encode row)) terms))))))
  (for-each emit! (vector->list (bit-forward-rows f)) (iota (vector-length (bit-forward-rows f))))
  (for-each (lambda (group)
              (let ([shift (term* 's0 (singleton (car group)))])
                (set! terms (cons `(bits-and ,shift ,(cdr group)) terms)))) shifts)
  `(lambda (s0) (lambda (item) ,(fold-right term+ 0 terms))))
