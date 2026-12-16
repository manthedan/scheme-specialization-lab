;; Run the actual guest procedure used for each proposed key. Count the
;; same CEK transitions and collection work as challenge-work. A hard
;; limit interrupts the guest even in the middle of a selection.
(define (drive-search source picker fuel)
  (define used 0)
  (define queries '())
  (define (charge n)
    (set! used (+ used n))
    (when (and fuel (> used fuel)) (error 'search-limit "selector work exhausted")))
  (define (select-key input)
    (set! queries (cons input queries))
    (parameterize ([on-collection-work charge])
      (let loop ([s (guest-call picker input)])
        (case (car s)
          [(done) (cadr s)]
          [(need) (error 'search "effectful selector")]
          [else (charge 1) (loop (step s))]))))
  (let ([result
         (parameterize ([rf-chooser select-key])
           (guard (e [(discovery-miss? e) (list 'declined (condition-message e))])
             (list 'accepted (discover-refinement source))))])
    (list result used (reverse queries))))
(define (drive-plan r)
  (assert (eq? (caar r) 'accepted))
  (cadar r))
(define bootstrap (drive-search rf-kernel rf-raw #f))
(define optimized-key (vector-ref (drive-plan bootstrap) 3))
(define fixed-point (drive-search rf-kernel optimized-key #f))
(assert (equal? (drive-plan bootstrap) (force rf-boot)))
(assert (equal? (drive-plan bootstrap) (drive-plan fixed-point)))
(assert (equal? (caddr bootstrap) (caddr fixed-point)))
(assert (pair? (caddr bootstrap)))
(assert (= (cadr bootstrap)
           (apply + (map (lambda (q) (cadr (challenge-work rf-raw (list q)))) (caddr bootstrap)))))
(call-with-output-file "out/refinement/self.scm"
  (lambda (p) (pretty-print (drive-plan fixed-point) p)) 'replace)
(assert (equal? (plan-program (read-one "out/refinement/self.scm")) optimized-key))

;; An independent exhaustive minimum, including the tie-break by bit mask.
(define (subsets xs)
  (if (null? xs) '(())
      (let ([tail (subsets (cdr xs))])
        (append tail (map (lambda (s) (cons (car xs) s)) tail)))))
(define (test-family features clauses)
  (let* ([m (length features)] [unit (expt 2 m)]
         [cost (lambda (s) (+ (* unit (length s)) (apply + (map (lambda (i) (expt 2 i)) s))))]
         [want (apply min (map cost
                      (filter (lambda (s)
                                (for-all (lambda (c) (exists (lambda (i) (memv i c)) s)) clauses))
                              (subsets features))))]
         [args (rf-columns features clauses)])
    (assert (= want (rf-execute rf-raw args) (rf-execute optimized-key args) (rf-auto args)))))
(define families (subsets (cdr (subsets (iota 3)))))
(for-each (lambda (cs) (test-family (iota 3) cs)) families)
(define widths '(3 6 8 9 12 15))
(define scaling
  (map (lambda (m)
         (let* ([src (rf-wide (sub1 m))]
                [raw (drive-search src rf-raw #f)]
                [fast (drive-search src optimized-key #f)])
           (assert (equal? (drive-plan raw) (drive-plan fast)))
           (assert (equal? (caddr raw) (caddr fast)))
           (assert (equal? (drive-plan fast) (discover-refinement src)))
           (assert (pair? (caddr raw)))
           (assert (for-all (lambda (q) (= (length q) (add1 (* 2 m)))) (caddr raw)))
           (list m (length (caddr raw)) (cadr raw) (cadr fast) (+ (cadr bootstrap) (cadr fast)))))
       widths))
(define fuel 100000)
(define stress-source (rf-wide 14))
(assert (guard (ex [(and (who-condition? ex) (eq? 'search-limit (condition-who ex))) #t])
          (drive-search stress-source rf-raw fuel) #f))
(let* ([cold (drive-search rf-kernel rf-raw fuel)]
       [result (drive-search stress-source (vector-ref (drive-plan cold) 3) (- fuel (cadr cold)))])
  (assert (equal? (drive-plan result) (discover-refinement stress-source)))
  (assert (= (+ (cadr result) (cadr cold)) (car (last-pair (car (last-pair scaling)))))))
(printf "Selector bootstrap ~s, second pass ~s, queries ~s~%Scaling ~s~%"
        (cadr bootstrap) (cadr fixed-point) (length (caddr bootstrap)) scaling)

;; One selector call with two singleton clauses, separate from the
;; multiple calls needed for a complete wide-program search above.
(define singleton-query (rf-columns (iota 12) '((0) (11))))
(define one-raw (challenge-work rf-raw (list singleton-query)))
(define one-fast (challenge-work optimized-key (list singleton-query)))
(assert (= (car one-raw) (car one-fast) (+ (* 2 (expt 2 12)) 1 (expt 2 11))))
