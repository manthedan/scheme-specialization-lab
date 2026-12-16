(load "lisp/research/lab.ss")
(load "lisp/branches/source.ss")
(load "lisp/branches/sums.ss")
(load "lisp/branches/symmetry.ss")
(load "lisp/branches/support.ss")
(load "lisp/branches/chain.ss")

;; The first two fields follow the structural compiler convention.
(define (branch-description p) (vector-ref p 2))
(define (branch-proof p) (vector-ref p 3))
(define (branch-reduction p) (vector-ref p 4))
(define (branch-machine p)
  (if (branch-reduction p) (direct-machine (branch-reduction p))
      (supports-machine (branch-proof p))))
(define (branch-chain p) (vector-ref p 5))
(define (branch-initial p) (if (branch-chain p) 0 (branch-mask-initial p)))
(define (branch-mask-initial p)
  (let ([r (branch-proof p)])
    (cond [(moments? r) (moments-initial r)]
          [(branch-reduction p) (direct-input (branch-reduction p) (supports-initial r))]
          [else (supports-initial r)])))
(define (verified-branches? p)
  (guard (ex [else #f])
    (let ([m (branch-description p)] [r (branch-proof p)] [d (branch-reduction p)])
      (and (equal? (vector-ref p 1) (branch-model-defs m))
           (if (moments? r)
               (and (not d) (not (branch-chain p)) (verify-moments m r))
               (and (verify-support m r)
                    (or (not (branch-chain p))
                        (verify-chain (branch-machine p) (branch-mask-initial p) (branch-chain p)))
                    (or (not d)
                        (and (equal? (direct-source d) (supports-machine r))
                             (verify-encoding (supports-machine r)
                               (if (null? (direct-trace d)) 0 (caddar (last-pair (direct-trace d))))
                               (direct-facts d) (cons (direct-inputs d) (direct-machine d)))))))))))
(define (discover-branches source . limit)
  (let* ([bound (if (null? limit) 96 (car limit))]
         [m (read-branches source)])
    (unless (and (fixnum? bound) (positive? bound) (<= (length limit) 1))
      (branch-bad "expected a positive basis limit" bound))
    (let* ([r (if (eq? (branch-model-mode m) 'sum)
                  (derive-moments m bound) (derive-support m bound))]
           ;; The upper bound is the symbolic basis we already have.
           ;; Keep that certified machine when no smaller one is found.
           [n (and (supports? r) (length (supports-basis r)))]
           [trial (and n (> n 1) (discover-direct (supports-machine r) n (* 4 n)))]
           [d (and trial (direct-machine trial) (< (atoms (direct-machine trial)) n) trial)]
           [p (vector 'branches (branch-model-defs m) m r d #f)])
      (when n (vector-set! p 5 (derive-chain (branch-machine p) (branch-mask-initial p))))
      (unless (verified-branches? p) (branch-bad "unproved branch factorization" source))
      p)))
(define (branch-report p)
  (let* ([m (branch-description p)] [r (branch-proof p)]
         [names (map cons (branch-model-vars m) (branch-model-names m))])
    (if (moments? r)
        (list 'path-sums
              (cons 'basis (map (lambda (f) (poly-code f (lambda (x) (lookup x names)))) (moments-basis r)))
              (list 'initial (branch-initial p)) (list 'step (moment-step m r)))
        (list 'path-existence
              (cons 'interchangeable
                    (map (lambda (g) (map (lambda (i) (list-ref (branch-model-names m) i)) g))
                         (supports-groups r)))
              (cons 'representatives
                    (map (lambda (mask)
                           (map cdr (filter (lambda (v) (possible? mask (lookup (car v) (support-vars m))))
                                            names))) (supports-basis r)))
              (list 'machine-bits (atoms (branch-machine p))) (list 'initial (branch-initial p))
              (if (branch-chain p)
                  (list 'counter (chain-step m r (branch-chain p)) (branch-read p))
                  (list 'action (support-select m r)))))))
(define (branch-step p)
  (let ([m (branch-description p)] [r (branch-proof p)])
    (cond [(moments? r) (moment-step m r)]
          [(branch-chain p) (chain-step m r (branch-chain p))]
          [else
           (let* ([q (branch-machine p)] [body (car (compile-transfer q))])
             (unless (equal? body (mix ai-language (cons 'dispatch (cdr q))))
               (error 'branch-step "transfer compiler disagrees with direct specialization"))
             `(let ((transfer ,(unary-program body)))
                (lambda (item) (lambda (state)
                  (transfer (cons ,(support-select m r) state))))))])))
(define (branch-read p)
  (cond [(moments? (branch-proof p))
         (if (null? (branch-initial p)) '(lambda (state) 0) '(lambda (state) (car state)))]
        [(branch-chain p)
         (let* ([c (branch-chain p)] [n (length (car c))] [k (cadr c)])
           `(lambda (state) ,(cond [(= 0 k) #t] [(= n k) #f] [(= (- n 1) k) (list '= 'state k)]
                                   [else (list '< (- k 1) 'state)])))]
        [else (let ([g (car (branch-machine p))])
                `(lambda (state) (if (= (bits-or state ,g) (+ state ,g)) #f #t)))]))
(define (branch-program p)
  ;; Exact integer inputs. Support algebra also needs nonnegativity.
  ;; Preserve the original computation on data outside the fast path.
  (let ([valid (if (moments? (branch-proof p)) #t '(if (< x 0) #f #t))])
    `(let ((push ,(branch-step p))
           (readout ,(branch-read p))
           (valid (rec check (ys)
                    (if (null? ys) #t
                        (let ((x (car ys)))
                          (if (whole? x) (if ,valid (check (cdr ys)) #f) #f))))))
       (lambda (xs)
         (if (valid xs)
             ((rec fold (ys)
                (lambda (state)
                  (if (null? ys) (readout state)
                      (fold (cdr ys) (push (car ys) state)))))
              xs ',(branch-initial p))
             (,(structural-original p) xs))))))

(load "lisp/branches/export.ss")
