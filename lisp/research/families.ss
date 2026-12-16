;; Two independent sources of opaque finite relations for the experiment.
;; Only the resulting tables and the goal cross into the guest.
(define (half-register width)
  (let* ([m (register-machine width #f)] [low (- (singleton (quotient width 2)) 1)])
    (cons (fold-left (lambda (g i) (if (possible? i low) (bitwise-ior g (singleton i)) g))
                     0 (iota (atoms m)))
          (cdr m))))

;; A packet names either one or two ports. Rotation and exchange rename
;; every port. Dispatch nondeterministically chooses one named port and
;; routes it through a fixed permutation. The observation accepts any
;; packet containing an address in the first half. Using a power of two
;; makes the affine routing function below a permutation.
(define (packet-points width)
  (apply append
         (map (lambda (hi) (map (lambda (lo) (cons lo hi)) (iota (+ 1 hi)))) (iota width))))
(define (packet-goal width accept?)
  (fold-left (lambda (g i p)
               (if (or (accept? (car p)) (accept? (cdr p))) (bitwise-ior g (singleton i)) g))
             0 (iota (quotient (* width (+ width 1)) 2)) (packet-points width)))
(define (packet-machine width)
  (unless (and (fixnum? width) (<= 4 width 128) (zero? (bitwise-and width (- width 1))))
    (error 'packet-machine "expected a power of two from 4 to 128"))
  (let* ([table (make-eqv-hashtable)] [packets (packet-points width)]
         [indices (iota (length packets))])
    (define (key a b) (+ (* width (min a b)) (max a b)))
    (define (dest a b) (singleton (hashtable-ref table (key a b) #f)))
    (define (rename name f)
      (cons name (map (lambda (i p) (cons i (dest (f (car p)) (f (cdr p))))) indices packets)))
    (define (route i) (let ([j (modulo (+ 1 (* 3 i)) width)]) (dest j j)))
    (for-each (lambda (p i) (hashtable-set! table (key (car p) (cdr p)) i)) packets indices)
    (list (packet-goal width (lambda (i) (< i (quotient width 2))))
          (rename 'rotate (lambda (i) (modulo (+ 1 i) width)))
          (rename 'exchange (lambda (i) (case i [(0) 1] [(1) 0] [else i])))
          (cons 'dispatch
                (map (lambda (i p) (cons i (bitwise-ior (route (car p)) (route (cdr p)))))
                     indices packets)))))
