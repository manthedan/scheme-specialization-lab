;; Entry point for the observational-domain experiments. The host makes
;; example relations, validates input, checks certificates, and meters
;; the guest. It never supplies a partition or a suggested representation.
(define ai-block (read-one "lisp/research/analyze.scm"))
(define ai-backward (read-one "lisp/research/learn.scm"))
(define ai-lower (read-one "lisp/research/lower.scm"))
(define ai-language (read-one "lisp/research/transfer.scm"))
(define ai-retarget (read-one "lisp/research/retarget.scm"))
(define ai-migrate (unstage (read-one "lisp/research/migrate.scm")))
(define ai-factor (list (read-one "lisp/research/factor.scm") ai-retarget))
(define ai-probes (unstage (read-one "lisp/research/probes.scm")))
(define ai-direct
  (list (unstage (read-one "lisp/research/direct.scm")) ai-probes
        ai-backward ai-retarget ai-lower))

(define (atoms m) (length (cdadr m)))
(define (singleton i) (bitwise-arithmetic-shift-left 1 i))
(define (in-mask? bits n)
  (and (integer? bits) (exact? bits) (>= bits 0) (<= (bitwise-length bits) n)))
(define (check-machine m)
  (unless (and (list? m) (pair? m) (pair? (cdr m)) (for-all (lambda (op) (and (list? op) (pair? op)
                (symbol? (car op)) (not (memq (car op) '(repeat either))))) (cdr m)))
    (error 'machine "expected an observation mask and named transition rows" m))
  (let ([n (atoms m)] [names (map car (cdr m))])
    (unless (and (in-mask? (car m) n) (= (length (union names)) (length names))
                 (for-all
                   (lambda (op)
                     (and (= n (length (cdr op)))
                          (for-all (lambda (r i) (and (pair? r) (equal? (car r) i) (in-mask? (cdr r) n)))
                                   (cdr op) (iota n))))
                   (cdr m)))
      (error 'machine "invalid mask, row alignment or instruction names" m)))
  m)

;; Build an opaque relation over all register values. A row's target is
;; a SET of atoms. No bit numbering is passed to the learner as a feature.
(define (register-machine width correlation?)
  (unless (and (fixnum? width) (<= 2 width 12)) (error 'register "expected 2 to 12 bits"))
  (let ([xs (iota (singleton width))])
    (define (op name f) (cons name (map (lambda (x) (cons x (singleton (f x)))) xs)))
    (define (bit x i) (if (bitwise-bit-set? x i) 1 0))
    (define (write-low x v) (+ (- x (bit x 0)) v))
    (cons (apply bitwise-ior (map singleton (filter odd? xs)))
          (append
            (list (op 'rotate (lambda (x) (+ (quotient x 2) (* (bit x 0) (singleton (- width 1))))))
                  (op 'swap (lambda (x) (+ x (bit x 0) (- (bit x 1)))))
                  (op 'copy-or (lambda (x) (write-low x (max (bit x 0) (bit x 1))))))
            (if correlation?
                (list (op 'both (lambda (x) (write-low x (* (bit x 0) (bit x 1)))))) '())))))
(load "lisp/research/families.ss")

;; Independent host semantics for the certificate. Boolean matrix-vector
;; product, using only the relation and masks in the claimed plan.
(define (relation-image rows mask)
  (fold-left (lambda (out row)
               (if (bitwise-bit-set? mask (car row)) (bitwise-ior out (cdr row)) out)) 0 rows))
(define (possible? goal mask) (not (zero? (bitwise-and goal mask))))
(define (relation-step machine name mask)
  (relation-image (cdr (assq name (cdr machine))) mask))
(define (execute-word machine start word)
  (fold-left (lambda (s name) (relation-step machine name s)) start word))
(define (signature facts s)
  (fold-right (lambda (f n) (+ (if (possible? (car f) s) 1 0) (* 2 n))) 0 facts))

;; Reconstruct each feature from its seed in reverse. With a structural
;; seed its word need not distinguish the original goal. Independently
;; check the requested observation and the simulation on each singleton.
;; Both semantics distribute over union, including the empty union.
(define (verify-encoding machine seed facts lowered)
  (guard (ex [else #f])
    (let* ([m (check-machine machine)] [q (check-machine (cdr lowered))]
           [embedding (car lowered)] [n (atoms m)] [k (atoms q)]
           [names (map car (cdr m))] [ix (iota n)])
      (define (pre-image op goal)
        (fold-left (lambda (s r) (if (possible? goal (cdr r)) (bitwise-ior s (singleton (car r))) s))
                   0 (cdr (assq op (cdr m)))))
      (and (in-mask? seed n) (list? facts) (= k (length facts)) (= n (length embedding))
           (equal? names (map car (cdr q)))
           (for-all (lambda (f) (= (car f) (fold-right pre-image seed (cdr f)))) facts)
           (for-all (lambda (r i) (equal? r (cons i (signature facts (singleton i))))) embedding ix)
           (for-all (lambda (i r)
                      (eq? (bitwise-bit-set? (car m) i) (possible? (car q) (cdr r)))) ix embedding)
           (for-all
             (lambda (raw reduced)
               (for-all
                 (lambda (edge encoded)
                   (= (signature facts (cdr edge)) (relation-image (cdr reduced) (cdr encoded))))
                 (cdr raw) embedding))
             (cdr m) (cdr q))))))
(define (verify-learning machine facts lowered)
  (and (pair? machine) (verify-encoding machine (car machine) facts lowered)))

(define (meter state)
  (let ([extra 0])
    (parameterize ([on-collection-work (lambda (n) (set! extra (+ n extra)))])
      (let ([result (measure state (lambda args (error 'meter "unexpected effect" args)) '=)])
        (list (car result) (+ extra (cadr result)))))))
(define (measured f . args) (meter (apply guest-call f args)))
(define (search-machine m prune? limit)
  (unless (and (fixnum? limit) (positive? limit)) (error 'learn "expected a positive fact limit"))
  (measured ai-backward (check-machine m) prune? limit))
;; A plan packages the source, learned predicates with witnesses,
;; embedding, and the compact machine. The counters include retirement.
(define-record-type learned
  (fields source facts embedding machine accepted search-work lower-work))
(define compact-machine learned-machine)
(define (learning-work plan) (+ (learned-search-work plan) (learned-lower-work plan)))
(define (learn-machine m . limit)
  (let* ([discovery (search-machine m #t (if (null? limit) 256 (car limit)))]
         [facts (cdar discovery)] [lowering (measured ai-lower m facts)] [result (car lowering)])
    (unless (verify-learning m facts result) (error 'learn "invalid observation certificate"))
    (make-learned m facts (car result) (cdr result) (caar discovery) (cadr discovery) (cadr lowering))))
(define (encode-state plan s)
  (unless (in-mask? s (atoms (learned-source plan))) (error 'encode "unknown atom" s))
  (relation-image (learned-embedding plan) s))
(define (separate plan a b)
  (unless (for-all (lambda (x) (in-mask? x (atoms (learned-source plan)))) (list a b))
    (error 'separate "unknown atom" a b))
  (let ([fact (find (lambda (f) (not (eq? (possible? (car f) a) (possible? (car f) b))))
                    (learned-facts plan))])
    (and fact (cdr fact))))

;; The old and new machines must use the same concrete atom identities.
;; Only the saved code is available. Never consult the original input.
(define (migrate-state old new code)
  (unless (and (= (atoms (learned-source old)) (atoms (learned-source new)))
               (in-mask? code (atoms (compact-machine old))))
    (error 'migrate-state "incompatible atom counts or saved code" code))
  (guest-result (guest-call ai-migrate (learned-embedding old) (learned-facts new) code)))

;; The new bits need not be observations. Several codes can decode to
;; the same old signature. Check that decoding commutes with *every*
;; transition, including on codes unreachable from any input.
(define (verify-factor plan candidate)
  (guard (ex [else #f])
    (let* ([d (car candidate)] [inputs (cadr candidate)]
           [new (check-machine (cddr candidate))] [old (compact-machine plan)])
      (define (rows? rows n k)
        (and (list? rows) (= n (length rows))
             (for-all (lambda (r i) (and (equal? (car r) i) (in-mask? (cdr r) k)))
                      rows (iota n))))
      (and (rows? d (atoms new) (atoms old))
           (rows? inputs (atoms (learned-source plan)) (atoms new))
           (equal? (map car (cdr new)) (map car (cdr old)))
           (for-all (lambda (r s) (= (relation-image d (cdr r)) (cdr s)))
                    inputs (learned-embedding plan))
           (for-all (lambda (r) (eq? (bitwise-bit-set? (car new) (car r))
                                      (possible? (car old) (cdr r)))) d)
           (for-all (lambda (op prev)
                      (for-all (lambda (edge r)
                                 (= (relation-image d (cdr edge))
                                    (relation-image (cdr prev) (cdr r))))
                               (cdr op) d))
                    (cdr new) (cdr old))))))
(define-record-type factored (fields decoder inputs machine work))
(define (factor-machine plan)
  (let* ([trial (measured ai-factor (compact-machine plan) (learned-embedding plan))]
         [candidate (car trial)])
    (unless (verify-factor plan candidate) (error 'factor "invalid decoding certificate"))
    (make-factored (car candidate) (cadr candidate) (cddr candidate) (cadr trial))))
(define (factor-input result s)
  (unless (in-mask? s (length (factored-inputs result))) (error 'factor-input "unknown atom" s))
  (relation-image (factored-inputs result) s))

;; A structural seed need not be observable in the source language.
;; Its words explain the origin of the latent bits, not separating
;; programs for the user's question. Keep this API separate from learned.
(define-record-type direct (fields source trace facts inputs machine work))
(define (discover-direct m . bounds)
  (let* ([limit (if (null? bounds) 64 (car bounds))]
         [budget (if (= (length bounds) 2) (cadr bounds) (and (fixnum? limit) (* 4 limit)))])
    (unless (and (<= (length bounds) 2) (fixnum? limit) (positive? limit)
                 (fixnum? budget) (positive? budget))
      (error 'discover-direct "expected positive per-trial and total fact limits"))
    (let* ([t (measured ai-direct (check-machine m) limit budget)]
           [trace (caar t)] [answer (cdar t)])
      (if (not answer)
          (make-direct m trace #f #f #f (cadr t))
          (let ([seed (if (null? trace) 0 (caddar (last-pair trace)))])
            (unless (verify-encoding m seed (car answer) (cdr answer))
              (error 'discover-direct "invalid direct encoding"))
            (make-direct m trace (car answer) (cadr answer) (cddr answer) (cadr t)))))))
(define (direct-input plan s)
  (unless (direct-machine plan) (error 'direct-input "no certified machine"))
  (unless (in-mask? s (atoms (direct-source plan))) (error 'direct-input "unknown atom" s))
  (relation-image (direct-inputs plan) s))

;; A different question over the same transitions. The original proof
;; still covers all steps. Check the new decoder on every singleton.
;; #f means the question needs information the old domain discarded.
(define (measured-retarget plan goal)
  (define raw (if (direct? plan) (direct-source plan) (learned-source plan)))
  (define q (if (direct? plan) (direct-machine plan) (compact-machine plan)))
  (define facts (if (direct? plan) (direct-facts plan) (learned-facts plan)))
  (define inputs (if (direct? plan) (direct-inputs plan) (learned-embedding plan)))
  (unless q (error 'retarget "no certified machine"))
  (unless (in-mask? goal (atoms raw)) (error 'retarget "bad goal" goal))
  (let* ([result (measured ai-retarget facts goal)] [decoder (car result)])
    (when decoder
      (unless (for-all (lambda (r) (eq? (bitwise-bit-set? goal (car r)) (possible? decoder (cdr r))))
                       inputs)
        (error 'retarget "invalid decoder")))
    (list (and decoder (cons decoder (cdr q))) (cadr result))))
(define (retarget plan goal) (car (measured-retarget plan goal)))

;; Generate the transfer compiler with mix(mix,mix), entirely in the CEK.
;; Construct it once. Reuse is measured separately from the bootstrap.
(define boot-transfer (delay (measured guest-mix mix-source mix-source)))
(define projected-transfer
  (delay (measured (unary-program (car (force boot-transfer))) ai-language)))
(define (compile-transfer m)
  (let ([s (cons 'dispatch (cdr (check-machine m)))])
    (measured (unary-program (car (force projected-transfer))) s)))
(define (interpreted-step m)
  (list (binary-program ai-language) (list 'quote (cons 'dispatch (cdr (check-machine m))))))
(define (query-program m step)
  `(let ((run-block (,ai-block ,step)))
     (lambda (start)
       (lambda (code)
         (let ((out (run-block code start)))
           (if (= (bits-or out ,(car m)) (+ out ,(car m))) #f #t))))))
(define (check-block m code)
  (define (valid? block)
    (and (list? block)
         (for-all (lambda (op)
                    (cond [(symbol? op) (assq op (cdr m))]
                          [(and (list? op) (pair? op))
                           (case (car op)
                             [(either) (and (= (length op) 3) (valid? (cadr op)) (valid? (caddr op)))]
                             [(repeat) (and (= (length op) 2) (valid? (cadr op)))]
                             [else #f])]
                          [else #f])) block)))
  (unless (valid? code) (error 'analysis "ill-formed block" code))
  code)
(define (ask plan mask code)
  (let* ([input (if (direct? plan) (direct-input plan mask) (encode-state plan mask))]
         [m (if (direct? plan) (direct-machine plan) (compact-machine plan))]
         [block (check-block m code)] [compiled (compile-transfer m)])
    (guest-result (guest-call (query-program m (unary-program (car compiled))) input block))))
