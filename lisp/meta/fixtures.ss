;; Two clocks with a one-bit phase relation. A tick changes the phase
;; and toggles the other clock. A pause changes neither. The replica can
;; be chosen anew on every step. Only numbered transitions reach the lab.
(define (clock-problem phases replicas)
  (unless (and (even? phases) (> phases 1) (positive? replicas))
    (error 'clock-problem "expected even phase count and positive replicas"))
  (let* ([n (* 2 phases replicas)] [ids (iota n)]
         [number (lambda (i) (modulo (+ (* (- n 1) i) 37) n))])
    (define (group phase light)
      (fold-left (lambda (mask r)
                   (bitwise-ior mask (singleton (number (+ (* replicas (+ (* phase 2) light)) r)))))
                 0 (iota replicas)))
    (define (action name advance?)
      (let ([rows (make-vector n)])
        (for-each
          (lambda (i)
            (let* ([q (quotient i replicas)] [phase (quotient q 2)] [light (modulo q 2)])
              (vector-set! rows (number i)
                (if advance? (group (modulo (+ phase 1) phases) (- 1 light))
                    (group phase light))))) ids)
        (cons name (map cons ids (vector->list rows)))))
    (list (list (group (- phases 1) 0) (action 'tick #t) (action 'pause #f))
          '((repeat ((either (tick) (pause)))))
          (group 0 0) (group (- phases 1) 1))))
