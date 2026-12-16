;; One guest transition plus metered bitmap and collection work. A
;; primitive is atomic. Discard its result if it crosses the budget.
(define-record-type attempt (fields status value work))
(define (bounded-run initial limit . hook)
  (define used 0)
  (define (charge n) (set! used (+ used n)))
  (define (stop) (make-attempt 'limit #f limit))
  (parameterize ([on-collection-work charge])
    (let loop ([s initial])
      (cond [(> used limit) (stop)]
            [(eq? 'done (car s)) (make-attempt 'done (cadr s) used)]
            [(= used limit) (stop)]
            [(eq? 'need (car s)) (error 'bounded-run "unexpected effect" (cadr s))]
            [else
             (let ([next (if (null? hook) s ((car hook) s (- limit used) charge))])
               (if (or (not next) (>= used limit)) (stop)
                   (begin (charge 1) (loop (step next)))))]))))

;; No special primitive for closure. The compiler emits ordinary guest
;; operations over an indexed table. todo is a subset of known. The
;; set difference below is subtraction because next contains known.
(define (worklist-source rows)
  (let ([hi (- (length rows) 1)])
    `(lambda (known)
       (lambda (todo)
         (let ((edges (list->array ',rows)))
           ((rec visit (seen)
              (lambda (pending)
                (if (= pending 0) seen
                    (let ((i (bits-first pending))
                          (one (bits-move 1 i ,hi))
                          (next (bits-or seen (array-ref edges i))))
                      (visit next (+ (- pending one) (- next seen)))))))
            known todo))))))
(define (optimized-analyzer proof)
  (unless (check-loop-proof proof) (rec-reject "invalid loop proof" 'optimize))
  (let ([rows (loop-proof-rows proof)])
    `(lambda (initial) (,(worklist-source rows) initial initial))))
(define (original-analyzer proof) `(lambda (x) ,(loop-proof-source proof)))

;; Independently follow edges from the seed. Check that every step
;; stays in the claimed set, then check equality. Derivations from
;; the seed prove the lower bound, so extra unreachable bits also fail.
(define (check-closure rows seed answer)
  (let ([n (length rows)] [edges (list->vector rows)])
    (and (in-mask? seed n) (in-mask? answer n)
         (= (bitwise-ior seed answer) answer)
         (let loop ([seen seed] [pending seed])
           (if (= pending 0) (= seen answer)
               (let* ([i (bitwise-first-bit-set pending)] [more (vector-ref edges i)]
                      [new (bitwise-and more (bitwise-not seen))])
                 (and (= more (bitwise-and answer more))
                      (loop (bitwise-ior seen new)
                            (bitwise-ior (bitwise-copy-bit pending i 0) new)))))))))
(define (transpose-dependencies rows)
  (let ([out (make-vector (length rows) 0)])
    (for-each (lambda (r i)
                (let loop ([bits r])
                  (unless (zero? bits)
                    (let ([j (bitwise-first-bit-set bits)])
                      (vector-set! out j (bitwise-copy-bit (vector-ref out j) i 1))
                      (loop (bitwise-copy-bit bits j 0))))))
              rows (iota (length rows)))
    (vector->list out)))
(define (dependency-machine rows)
  (list 0 (cons 'depends (map cons (iota (length rows)) (transpose-dependencies rows)))))
(define dependency-query '((repeat (depends))))
