(load "research-lab.ss")

(define (save-data path data)
  (call-with-output-file path (lambda (out) (pretty-print data out)) 'replace))
(define (members mask)
  (filter (lambda (i) (bitwise-bit-set? mask i)) (iota (bitwise-length mask))))
(define (distinct-masks xs)
  ;; Masks can be bignums. Compare by value, even beyond a machine word.
  (fold-left (lambda (seen x) (if (memv x seen) seen (cons x seen))) '() xs))
(define (classes p)
  (length (distinct-masks (map (lambda (s) (encode-state p s)) (iota (singleton (atoms (learned-source p))))))))

;; Can the saved state of a running analysis survive a language change?
(define old (learn-machine (register-machine 3 #f)))
(define new (learn-machine (register-machine 3 #t)))
(define upgrades (map (lambda (c) (migrate-state old new c)) (iota 8)))
(define example (list-ref upgrades 3))
(assert (equal? example '(ambiguous 6 8 (both))))
(assert (not (separate old 6 8)))
(assert (equal? (separate new 6 8) '(both)))
(assert (equal? (map classes (list old new)) '(8 19)))
(printf "Three-bit register, all 256 input sets. Classes ~s, with AND ~s.~%" (classes old) (classes new))
(printf "Facts before ~s~%Facts after  ~s~%" (learned-facts old) (learned-facts new))
(printf "Exactly ~s of 8 saved codes migrate. Code 3 could mean ~s or ~s. Test ~s returns ~s.~%"
        (length (filter (lambda (r) (eq? (car r) 'ok)) upgrades))
        (members (cadr example)) (members (caddr example)) (cadddr example)
        (map (lambda (s) (ask new s (cadddr example))) (list (cadr example) (caddr example))))

;; Control search closes under every distinct preimage. Check the
;; pruned basis still expresses every test found by that control.
(define (compare-search width)
  (let* ([m (register-machine width #f)] [full (search-machine m #f 256)]
         [p (learn-machine m)] [q (compact-machine p)] [again (learn-machine q)])
    (assert (= (caar full) (- (singleton width) 1)))
    (assert (= (learned-accepted p) (atoms q) width))
    (assert (for-all (lambda (i) (= i (encode-state p (singleton i)))) (iota (atoms m))))
    (assert (for-all (lambda (f) (retarget p (car f))) (cdar full)))
    (assert (equal? q (compact-machine again)))
    (printf "~a   ~a   ~a   ~a   ~a   ~a   ~a~%" width (atoms m) (caar full) (learned-accepted p)
            (cadr full) (learned-search-work p) (learned-lower-work p))
    p))
(printf "~%Bits / atoms / all tests / accepted / full search / pruned search / lowering~%")
(for-each compare-search '(2 3 4 5 6 7))
(define p (compare-search 8))
(define m (learned-source p))
(define q (compact-machine p))
(define fixed (learn-machine q))
(printf "Learning on the learned machine yields the same source in ~s work units.~%" (learning-work fixed))
(save-data "out/learned-machine.scm" q)
(save-data "out/learned-facts.scm" (learned-facts p))

;; Ablation. Same guest block interpreter, same initial set {1}.
(define block '((repeat ((either (rotate) (swap)))) copy-or))
(define (compare-query machine start)
  (let* ([body (compile-transfer machine)]
         [plain (measured (query-program machine (interpreted-step machine)) start block)]
         [fast (measured (query-program machine (unary-program (car body))) start block)])
    (assert (and (car plain) (car fast)))
    (printf "~s rows per instruction. Interpret ~s, specialized ~s, compile ~s.~%"
            (atoms machine) (cadr plain) (cadr fast) (cadr body))
    (car body)))
(printf "~%Generator ~s, transfer compiler ~s. Query ~s~%"
        (cadr (force boot-transfer)) (cadr (force projected-transfer)) block)
(compare-query m (singleton 1))
(define residual (compare-query q (encode-state p (singleton 1))))
(save-data "out/learned-transfer.scm" residual)

;; Only the compact analysis and its initial summary survive the restart.
(define query (query-program q (unary-program residual)))
(checkpoint "out/learned-query.img" (advance (guest-call query (encode-state p (singleton 1)))))

;; Can any of the low half of the bits be set? Start fresh. No previous
;; solution is given to either the learner or the row factorization.
(define (half width)
  (let* ([source (register-machine width #f)] [low (- (singleton (quotient width 2)) 1)]
         [goal (fold-left (lambda (g i) (if (possible? i low) (bitwise-ior g (singleton i)) g))
                          0 (iota (atoms source)))]
         [direct (learn-machine (cons goal (cdr source)))]
         [result (factor-machine direct)] [small (factored-machine result)])
    (assert (= (atoms small) width))
    (printf "~a   ~a   ~a   ~a   ~a   ~a~%" width (atoms source) (length (learned-facts direct))
            (atoms small) (learning-work direct) (factored-work result))
    (cons direct result)))
(printf "~%Low half. Bits / atoms / predicates / generators / learning / factoring~%")
(for-each half '(2 4 6))
(define pair8 (half 8))
(half 10)
(define direct (car pair8))
(define result (cdr pair8))
(define goal (car (learned-source direct)))
(save-data "out/factored-machine.scm" (factored-machine result))
(save-data "out/factored-decoder.scm" (factored-decoder result))

;; Compare to learning on the prior domain and to simply changing its
;; final test. The two routes to the small machine agree byte for byte.
(define reuse (measured-retarget p goal))
(define via (learn-machine (car reuse)))
(define roundtrip (factor-machine via))
(save-data "out/low-half-tests.scm" (learned-facts via))
(assert (equal? (compact-machine direct) (compact-machine via)))
(assert (equal? (car reuse) (factored-machine result)))
(assert (equal? (car reuse) (factored-machine roundtrip)))
(assert (for-all (lambda (i)
                   (= (encode-state direct (singleton i))
                      (encode-state via (encode-state p (singleton i))))) (iota (atoms m))))
(printf "~%Question changed to any of the four low bits. Learn directly ~s, via prior domain ~s + ~s.~%"
        (learning-work direct) (cadr reuse) (learning-work via))
(printf "Same ~s-predicate machine. Factoring it independently recovered the previous ~s-bit machine.~%"
        (atoms (compact-machine direct)) (atoms (car reuse)))
(printf "Round trip on the small machine, 8 -> 70 -> 8. Exact source equality, ~s + ~s work.~%"
        (learning-work via) (factored-work roundtrip))
;; These distinct intermediate codes have identical future observations.
(assert (= (encode-state via 31) (encode-state via 63)))
(assert (not (= (factor-input roundtrip 31) (factor-input roundtrip 63))))
(compare-query (compact-machine direct) (encode-state direct (singleton 1)))
(assert (equal? residual (compare-query (factored-machine result) (factor-input result (singleton 1)))))
;; Each possible input set has the same observed answers as one singleton.
;; 164 reachable signatures require at least eight bits for any exact code.
(define signatures
  (distinct-masks (map (lambda (i) (encode-state direct (singleton i))) (iota 256))))
(assert (= (length signatures) 164))
(assert (equal? (map (lambda (r) (cdr r)) (factored-decoder result))
                (map (lambda (i) (encode-state direct (singleton (singleton i)))) (iota 8))))
(printf "~s distinguishable singleton inputs. Seven bits would have only 128 codes.~%" (length signatures))
