;; Turn any checked finite right fold into a left-to-right stream.
;; A forward state is the set of possible suffix states that would make
;; the prefix seen so far accept. Reading c takes a preimage under push(c).
;; The existing guest learner discovers this family with pruning off.
(define-record-type forward (fields masks cuts moves answers))

(define (forward-relation p)
  (let ([ids (iota (finite-state-count p))])
    (cons
      (fold-left (lambda (mask i)
                   (if (vector-ref (finite-answers p) i) (+ mask (singleton i)) mask))
                 0 ids)
      (map (lambda (j)
             (cons (string->symbol (format "cell~a" j))
                   (map (lambda (i) (cons i (singleton (list-ref (vector-ref (finite-moves p) i) j))))
                        ids)))
           (iota (length (cell-items (finite-cuts p))))))))

;; Check both boundaries and every square of the simulation against the
;; original fold. The result after prefix w is membership of the empty
;; suffix in its mask. This proof needs no bound on future text length.
(define (verified-forward? p f)
  (guard (ex [else #f])
    (let* ([masks (forward-masks f)] [n (vector-length masks)]
           [qs (iota (finite-state-count p))] [moves (forward-moves f)]
           [answers (forward-answers f)] [empty (car (summary-empty p))])
      (and (verified-finite-updates? p)
           (equal? (forward-cuts f) (finite-cuts p))
           (= n (vector-length moves) (vector-length answers))
           (for-all (lambda (q)
                      (eq? (bitwise-bit-set? (vector-ref masks 0) q)
                           (vector-ref (finite-answers p) q))) qs)
           (for-all
             (lambda (i)
               (let ([m (vector-ref masks i)] [row (vector-ref moves i)])
                 (and (in-mask? m (length qs))
                      (eq? (bitwise-bit-set? m empty) (vector-ref answers i))
                      (for-all
                        (lambda (q)
                          (for-all (lambda (dst s)
                                     (eq? (bitwise-bit-set? (vector-ref masks dst) q)
                                          (bitwise-bit-set? m s)))
                                   row (vector-ref (finite-moves p) q))) qs))))
             (iota n))))))

(define (discover-forward p)
  (define machine (check-machine (forward-relation p)))
  ;; There are at most 2^n subsets. Stop the guest well before it can
  ;; exhaust a large powerset. An incomplete search is never used.
  (define end (advance (guest-call ai-backward machine #f (singleton (atoms machine))) 2000000))
  (unless (eq? (car end) 'done) (rec-reject "forward discovery budget exhausted" (atoms machine)))
  (let* ([masks (list->vector (map car (cdadr end)))]
         [empty (car (summary-empty p))] [ids (make-eqv-hashtable)])
    (define (destination op mask)
      (let ([pre (fold-left (lambda (s r)
                              (if (possible? mask (cdr r)) (+ s (singleton (car r))) s))
                            0 (cdr op))])
        (hashtable-ref ids pre #f)))
    (do ([i 0 (+ i 1)]) ((= i (vector-length masks)))
      (hashtable-set! ids (vector-ref masks i) i))
    (let ([f (make-forward masks (finite-cuts p)
               (vector-map (lambda (m) (map (lambda (op) (destination op m)) (cdr machine))) masks)
               (vector-map (lambda (m) (bitwise-bit-set? m empty)) masks))])
      (unless (verified-forward? p f) (error 'discover-forward "invalid forward simulation"))
      f)))

(load "lisp/forward-bits.ss")

;; The table is convenient for small machines. A direct bit transfer
;; avoids constructing a potentially exponential graph for larger ones.
(define (forward-stream p)
  (if (> (finite-state-count p) 8) (discover-bit-forward p)
      (guard (ex [(discovery-miss? ex) (discover-bit-forward p)])
        (discover-forward p))))
(define (forward-initial f)
  (if (bit-forward? f) (bit-forward-initial f) 0))
(define (forward-step-source f)
  (if (bit-forward? f) (bit-forward-step f)
      `(lambda (s0)
         (lambda (item)
           ,(state-select
              (map (lambda (row) (cell-select (forward-cuts f) row))
                   (vector->list (forward-moves f))))))))
(define (forward-read-source f)
  `(lambda (s0) ,(if (bit-forward? f) (bit-forward-ref (bit-forward-output f))
                     (state-select (vector->list (forward-answers f))))))
(define (forward-program f . initial)
  `(let ((push ,(forward-step-source f)) (finish ,(forward-read-source f)))
     (lambda (xs)
       ((rec scan (rest)
          (lambda (state)
            (if (null? rest) (finish state)
                (scan (cdr rest) (push state (car rest)))))) xs
        ,(if (null? initial) (forward-initial f) (car initial))))))
