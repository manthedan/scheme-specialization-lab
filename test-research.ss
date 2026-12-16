(load "research-lab.ss")

(load "lisp/research/reference.ss")

(define checks 0)
(define (check-execution plan blocks)
  (let* ([m (learned-source plan)] [q (compact-machine plan)]
         [f (factor-machine plan)] [r (factored-machine f)]
         [gen (car (compile-transfer q))] [small (car (compile-transfer r))]
         [raw (list ai-block (interpreted-step m))]
         [compact (list ai-block (interpreted-step q))]
         [compiled (list ai-block (unary-program gen))]
         [factored (list ai-block (unary-program small))])
    (assert (equal? gen (guest-result (guest-call guest-mix ai-language (cons 'dispatch (cdr q))))))
    (for-each
      (lambda (code)
        (check-block m code)
        (for-each
          (lambda (s)
            (let* ([expected (reference m s code)] [encoded (encode-state plan s)]
                   [out (encode-state plan expected)]
                   [latent (guest-result (guest-call factored code (factor-input f s)))])
              (assert (= expected (guest-result (guest-call raw code s))))
              (assert (= out (guest-result (guest-call compact code encoded))
                         (guest-result (guest-call compiled code encoded))
                         (relation-image (factored-decoder f) latent)))
              (assert (eq? (possible? (car m) expected) (possible? (car r) latent)))
              (set! checks (+ 1 checks))))
          (masks (atoms m))))
      blocks)))

(define a (learn-machine (register-machine 3 #f)))
(define b (learn-machine (register-machine 3 #t)))
(define blocks
  '(() (swap) (copy-or rotate) ((either (rotate swap) (copy-or)))
    ((repeat ((either (rotate) (swap)))) copy-or)
    ((repeat ((repeat (swap)) rotate)) (either () (rotate copy-or)))))
(check-execution a blocks)
(check-execution b (append blocks '((both) (rotate (repeat (both swap rotate)) both))))
(define branchy '(5 (left (0 . 3) (1 . 0) (2 . 5)) (right (0 . 0) (1 . 4) (2 . 2))))
(check-execution (learn-machine branchy)
                 '(() (left) (right left) ((repeat ((either (right) (left))))) ((repeat (left)) right)))
(check-execution (learn-machine (cons 0 (cdr branchy))) '(() (left) ((repeat (right)))))
(printf "Compared four guest executions with concrete reachability for ~s block/input cases.~%" checks)

;; Exhaust every pair of binary relations over two atoms, and every
;; possible observed subset. This includes dead ends and nondeterminism.
(define (check-observations plan)
  (let* ([m (learned-source plan)] [all (masks (atoms m))]
         [raw (cdar (search-machine m #f 256))])
    (for-each
      (lambda (s)
        (for-each
          (lambda (t)
            (let ([w (separate plan s t)] [same? (= (signature raw s) (signature raw t))])
              (assert (eq? (not w) same?))
              (when w
                (assert (not (eq? (possible? (car m) (execute-word m s w))
                                  (possible? (car m) (execute-word m t w))))))))
          all))
      all)))
(for-each
  (lambda (i)
    (let* ([m (list (modulo i 4) (tiny 'l (modulo (quotient i 4) 16)) (tiny 'r (quotient i 64)))]
           [plan (learn-machine m)])
      (check-observations plan)
      (factor-machine plan)))
  (iota 1024))
(printf "Verified all 1,024 two-atom machines with two instructions and all start-set pairs.~%")

(define opaque (learn-machine (scramble (cons #xeeee (cdr (register-machine 4 #f))))))
(assert (= 6 (atoms (compact-machine opaque))))
(assert (= 4 (atoms (factored-machine (factor-machine opaque)))))
;; This alphabet admits every union of bit tests and rejects the rest.
(for-each
  (lambda (g)
    (let* ([q (retarget a g)]
           [expressible? (exists (lambda (k)
                                    (for-all (lambda (i) (eq? (possible? i k) (bitwise-bit-set? g i)))
                                             (iota 8))) (iota 8))])
      (assert (eq? (and q #t) expressible?))
      (when q
        (let ([via (learn-machine q)] [direct (learn-machine (cons g (cdr (learned-source a))))])
          (assert (equal? (compact-machine via) (compact-machine direct)))))))
  (iota 256))

;; Compare migration with all concrete states consistent with each code.
(define (check-migration src dest)
  (let ([all (masks (atoms (learned-source src)))])
    (for-each
      (lambda (code)
        (let ([past (filter (lambda (s) (= code (encode-state src s))) all)])
          (if (null? past)
              (assert (raises? (lambda () (migrate-state src dest code))))
              (let* ([result (migrate-state src dest code)] [expected (encode-state dest (car past))]
                     [m (learned-source dest)])
                (if (for-all (lambda (s) (= expected (encode-state dest s))) past)
                    (assert (equal? result (list 'ok expected)))
                    (let ([x (cadr result)] [y (caddr result)] [word (cadddr result)])
                      (assert (eq? (car result) 'ambiguous))
                      (assert (and (memv x past) (memv y past)))
                      (assert (not (possible? (car m) (reference m x word))))
                      (assert (possible? (car m) (reference m y word)))))))))
      (masks (atoms (compact-machine src))))))
(check-migration a b)
(check-migration b a)
(assert (equal? (migrate-state a b 3) '(ambiguous 6 8 (both))))
(printf "Checked all 256 new goals, renamed relations, and every migration code in both directions.~%")

;; Corrupt witnesses, embedding rows, observation, and transition tables.
(define src (learned-source a))
(define enc (learned-embedding a))
(define facts (learned-facts a))
(define q (compact-machine a))
(define (flip rows) (cons (cons 0 (bitwise-xor 1 (cdar rows))) (cdr rows)))
(define (corrupt m) (cons (car m) (cons (cons (caadr m) (flip (cdadr m))) (cddr m))))
(assert (not (verify-learning src (cons '(170 rotate) (cdr facts)) (cons enc q))))
(assert (not (verify-learning src facts (cons (flip enc) q))))
(assert (not (verify-learning src facts (cons enc (cons 0 (cdr q))))))
(assert (not (verify-learning src facts (cons enc (corrupt q)))))
(define f (factor-machine a))
(define d (factored-decoder f))
(define e (factored-inputs f))
(define r (factored-machine f))
(assert (not (verify-factor a (cons (flip d) (cons e r)))))
(assert (not (verify-factor a (cons d (cons (flip e) r)))))
(assert (not (verify-factor a (cons d (cons e (corrupt r))))))
(for-each (lambda (m) (assert (raises? (lambda () (learn-machine m)))))
          '(() (0) (2 (x (0 . 0))) (0 (x (0 . 1)) (x (0 . 1)))
            (0 (x (0 . 2))) (0 (repeat)) (0 (x (1 . 0))) (0 (x (0 . 0)) (y))))
(for-each (lambda (code) (assert (raises? (lambda () (check-block src code)))))
          '((both) ((repeat unknown)) ((either () (bad))) ((repeat () ())) (3)))
(assert (raises? (lambda () (learn-machine src 2))))
(assert (raises? (lambda () (encode-state a -1))))
(assert (raises? (lambda () (migrate-state a opaque 0))))
(printf "Rejected altered proofs, malformed inputs, impossible codes and exhausted search budgets.~%")
