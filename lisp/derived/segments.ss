;; Transpose a fold over starting positions into a fold over endpoints.
;; P[j] is the sum of the extracted increments through item j-1. A scan
;; starting at i observes seed + P[j] - P[i] when it consumes item j-1.
;; The old position is therefore needed only via moments at each P[i].
(define (endpoint-program op delta seed target distance)
  (define total? (eq? op '+))
  (define record
    (if total?
        '(let ((v (hash-get seen prefix (cons 0 0))))
           (hash-put seen prefix (cons (+ 1 (car v)) (+ i (cdr v)))))
        '(if (hash-has? seen prefix) seen (hash-put seen prefix i))))
  (define answer
    (if total?
        `(let ((v (hash-get table key (cons 0 0))))
           (+ best (- (* (+ i ,distance) (car v)) (cdr v))))
        `(if (hash-has? table key)
             (max best (- (+ i ,distance) (hash-get table key 0))) best)))
  `(lambda (input)
     ((rec scan (xs) (lambda (i) (lambda (prefix) (lambda (seen) (lambda (best)
        (if (null? xs) best
            (let ((item (car xs)) (table ,record)
                  (next (+ prefix ,delta)) (key ,(term+ 'next (- seed target))))
              (scan (cdr xs) (+ i 1) next table ,answer))))))))
      input 0 0 (empty-hash) 0)))

(define (band-program delta seed lo hi)
  `(lambda (input)
     ((rec scan (xs) (lambda (i) (lambda (prefix) (lambda (seen) (lambda (best)
        (if (null? xs) best
            (let ((item (car xs)) (next (+ prefix ,delta))
                  (table (ordered-add seen prefix 1)) (n (+ 1 i))
                  (below (sum-below table ,(term+ 'next (- seed hi))))
                  (above (sum-above table ,(term+ 'next (- seed lo)))))
              (scan (cdr xs) n next table (+ best (- n (+ below above)))))))))))
      input 0 0 (empty-ordered) 0)))

(define (derive-segments defs)
  (segment-equation defs
    (lambda (op seed distance next term)
      (define increment (derive-linear next 'z '(item)))
      (derive-require (and (memq op '(+ max)) (exact-real? seed) (equal? (car increment) 1)
                           (derive-form? term 'if 3) (equal? (cadddr term) 0))
                      "expected a translated state with conditional reward")
      (let ([test (cadr term)] [delta (cadr increment)])
        (if distance
            (begin
              (derive-require (and (derive-form? test '= 2) (eq? (caddr term) 'distance))
                              "expected a position reward at equality")
              (let* ([a (cadr test)] [b (caddr test)]
                     [target (cond [(equal? next a) b] [(equal? next b) a]
                                   [(or (equal? next (list '- a b)) (equal? next (list '- b a))) 0]
                                   [else #f])])
                (derive-require (exact-real? target) "no fixed target")
                (derived-plan 'endpoints defs (list op delta seed target distance)
                              (endpoint-program op delta seed target distance))))
            (let ()
              (define (bound cmp lower?)
                (derive-require (and (derive-form? cmp 'if 3) (equal? (cddr cmp) '(#f #t))
                                     (derive-form? (cadr cmp) '< 2)) "expected a closed bound")
                (let ([a (cadadr cmp)] [b (caddr (cadr cmp))])
                  (derive-require (equal? next (if lower? a b)) "different observations")
                  (if lower? b a)))
              (derive-require (and (eq? op '+) (equal? (caddr term) 1)
                                   (derive-form? test 'if 3) (eq? #f (cadddr test))) "expected a band count")
              (let ([lo (bound (cadr test) #t)] [hi (bound (caddr test) #f)])
                (derive-require (and (exact-real? lo) (exact-real? hi) (<= lo hi)) "empty or varying band")
                (derived-plan 'endpoints defs (list 'band delta seed lo hi)
                              (band-program delta seed lo hi)))))))))
