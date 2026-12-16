(load "research-lab.ss")
(load "lisp/research/reference.ss")

;; Where the old construction is affordable, compare the actual machine
;; tables up to a bijection of bits. The encodings of saturated inputs
;; may differ, even though their decoded answers agree.
(define (compare-bases m width)
  (let* ([p (discover-direct m width width)] [q (direct-machine p)]
         [old (factor-machine (learn-machine m))] [r (factored-machine old)]
         [ix (iota width)]
         [rename (map (lambda (i)
                        (let ([row (find (lambda (row) (= (cdr row) (singleton i))) (factored-inputs old))])
                          (cons i (direct-input p (singleton (car row)))))) ix)])
    (define (transport s) (relation-image rename s))
    (assert (= width (atoms q) (atoms r)))
    (assert (equal? (list-sort < (map cdr rename)) (map singleton ix)))
    (assert (= (car q) (transport (car r))))
    (for-each
      (lambda (op)
        (for-each (lambda (row)
                    (assert (= (transport (cdr row))
                               (relation-step q (car op) (transport (singleton (car row)))))))
                  (cdr op)))
      (cdr r))))
(for-each (lambda (w) (compare-bases (half-register w) w)) '(2 4 6 8))
(for-each (lambda (w) (compare-bases (packet-machine w) w)) '(4 8))
(printf "The two routes produced isomorphic machines on six controls.~%")

(define (check-scramble m width)
  (let* ([opaque (scramble m)] [p (discover-direct opaque width width)])
    (assert (= (atoms (direct-machine p)) width))
    (assert (= width (list-ref (car (direct-trace p)) 3)))
    (assert (equal? '(x y z) (map car (cdr (direct-machine p)))))))
(check-scramble (half-register 8) 8)
(check-scramble (packet-machine 16) 16)
(assert (raises? (lambda () (learn-machine (half-register 8) 8))))
(define port0 (packet-goal 8 zero?))
(define packets (packet-machine 8))
(define from-tests (learn-machine packets))
(define from-structure (discover-direct packets))
(assert (not (retarget from-tests port0)))
(define only-zero (retarget from-structure port0))
(assert only-zero)
;; Any four ports intersect each set of five. Asking for port 0
;; distinguishes the histories using the latent code alone.
(define (single-packets ports)
  (pack (map (lambda (i) (+ i (quotient (* i (+ i 1)) 2))) ports)))
(define a (single-packets '(0 1 2 3 4)))
(define b (single-packets '(1 2 3 4 5)))
(assert (not (separate from-tests a b)))
(assert (possible? (car only-zero) (direct-input from-structure a)))
(assert (not (possible? (car only-zero) (direct-input from-structure b))))

;; Rebuild the structural probes independently, with pairwise tests.
(define (valid-probe? m entry)
  (let* ([rows (cdr (assq (cadr entry) (cdr m)))] [seed (caddr entry)])
    (define (sources pred) (pack (map car (filter pred rows))))
    (define (hits r t) (possible? t (cdr r)))
    (case (car entry)
      [(shared) (= seed (sources (lambda (r)
                                   (exists (lambda (s) (and (not (= (car r) (car s))) (hits r (cdr s)))) rows))))]
      [(branch) (= seed (sources (lambda (r) (> (bitwise-bit-count (cdr r)) 1))))]
      [(dead) (= seed (sources (lambda (r) (zero? (cdr r)))))]
      [(fiber) (and (> (bitwise-bit-count seed) 1)
                    (exists (lambda (j) (= seed (sources (lambda (r) (hits r (singleton j))))))
                            (iota (atoms m))))]
      [(boundary) (= seed (sources (lambda (r)
                                     (and (bitwise-bit-set? (car m) (car r)) (not (hits r (car m)))))))]
      [else #f])))
(define (check-run p blocks)
  (let* ([m (direct-source p)] [q (direct-machine p)]
         [step (unary-program (car (compile-transfer q)))]
         [program (list ai-block step)])
    (for-each
      (lambda (code)
        (for-each
          (lambda (s)
            (let* ([expected (reference m s code)]
                   [out (guest-result (guest-call program code (direct-input p s)))])
              (assert (= (direct-input p expected) out))
              (assert (eq? (possible? (car m) expected) (possible? (car q) out)))))
          (masks (atoms m))))
      blocks)))
(check-run (discover-direct (half-register 3))
           '(() (copy-or) (swap rotate) ((repeat ((either (swap) (rotate)))) copy-or)))
(check-run (discover-direct (packet-machine 4))
           '(() (dispatch) ((either (exchange) (rotate dispatch)))
             ((repeat ((either (dispatch) (exchange)))) rotate)))
(printf "Checked hidden labels, a tight budget, and 5,120 concrete starts and blocks against compiled execution.~%")

;; Count misses rather than using a slow fallback. Check all successes
;; on every possible set using an independent list-based interpreter.
(define proved 0)
(define retries 0)
(for-each
  (lambda (i)
    (let* ([m (list (modulo i 4) (tiny 'l (modulo (quotient i 4) 16)) (tiny 'r (quotient i 64)))]
           [p (discover-direct m 4 8)] [q (direct-machine p)] [log (direct-trace p)])
      (assert (for-all (lambda (t) (valid-probe? m t)) log))
      (assert (<= (apply + (map (lambda (t) (list-ref t 3)) log)) 8))
      (if q
          (begin
            (set! proved (+ proved 1))
            (when (> (length log) 1) (set! retries (+ retries 1)))
            (for-each
              (lambda (s)
                (for-each
                  (lambda (code)
                    (let ([expected (reference m s code)]
                          [out (reference q (direct-input p s) code)])
                      (assert (= (direct-input p expected) out))
                      (assert (eq? (possible? (car m) expected) (possible? (car q) out)))))
                  '(() (l) (r) ((repeat ((either (r) (l)))) r))))
              (iota 4)))
          (assert (and (not (direct-inputs p)) (not (direct-facts p)))))))
  (iota 1024))
(printf "All 1,024 two-point machines. Certified ~s (~s after retries), explicit misses ~s.~%"
        proved retries (- 1024 proved))

(define original (half-register 4))
(define good (discover-direct original))
(define q (direct-machine good))
(define seed (caddar (direct-trace good)))
(define fs (direct-facts good))
(define e (direct-inputs good))
(define (valid? seed fs e q) (verify-encoding original seed fs (cons e q)))
(assert (valid? seed fs e q))
(assert (not (valid? 0 fs e q)))
(assert (not (valid? seed (cons (list (caar fs) 'bogus) (cdr fs)) e q)))
(assert (not (valid? seed fs (cons '(0 . 1) (cdr e)) q)))
(assert (not (valid? seed fs e (cons 0 (cdr q)))))
(assert (not (valid? seed fs e (cons (car q) (cons (cons (caadr q) (cons '(0 . 0) (cddadr q))) (cddr q))))))
(assert (ask good 2 '()))
(assert (not (ask good 2 '(rotate))))
(define miss (discover-direct (register-machine 3 #t) 3 5))
(assert (not (direct-machine miss)))
(assert (equal? (map (lambda (r) (cdddr r)) (direct-trace miss)) '((3 limit) (2 limit))))
(assert (raises? (lambda () (ask miss 1 '()))))
(assert (raises? (lambda () (retarget miss 0))))
(assert (= 7 (atoms (direct-machine (discover-direct (register-machine 3 #t) 16)))))
(assert (not (direct-machine (discover-direct '(3 (identity (0 . 1) (1 . 2)))))))
(define empty (discover-direct '(0 (nothing))))
(assert (not (ask empty 0 '((repeat (nothing))))))
(assert (raises? (lambda () (direct-input good -1))))
(assert (raises? (lambda () (discover-direct original 0))))
(assert (raises? (lambda () (discover-direct original 1 0))))
(assert (raises? (lambda () (discover-direct original 1 2 3))))
(assert (raises? (lambda () (discover-direct '(3 (broken (0 . 8)))))))
(printf "Rejected corrupted proofs and partial searches. A correlation-sensitive example needed seven features.~%")
