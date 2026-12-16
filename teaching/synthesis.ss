;; Teacher only. This file is never loaded in the scoring process.
;; Search for a sufficient set of function observations or positions.
;; Search is driven by failed induction obligations, never test examples.
(define on-proposal (make-parameter (lambda args (void))))
(define (check-proposal task lesson)
  (guard (e [(discovery-miss? e)
             ((on-proposal) lesson 'reject (condition-message e)
                            (if (irritants-condition? e) (condition-irritants e) '()))
             #f])
    (instantiate task lesson)
    ((on-proposal) lesson 'accept)
    lesson))

;; Generate a decoder from a proposed set of evaluation points. The
;; checker has no interpolation or degree search. It expands the result
;; and asks for identities on arbitrary old answers and arbitrary input.
(define (interpolation-basis xs)
  (map (lambda (x)
         (poly-code
           (fold-left (lambda (p y)
                        (if (= x y) p
                            (branch-product p (pscale (/ 1 (- x y)) (p- (pvar 'z) (pconst y))))))
                      (pconst 1) xs) values)) xs))

(define (subsets xs)
  (if (null? xs) '(())
      (let ([tail (subsets (cdr xs))])
        (append tail (map (lambda (ys) (cons (car xs) ys)) tail)))))
(define (roles n)
  (if (zero? n) '(())
      (append (map (lambda (i) (map (lambda (j) (if (= i j) 'number 'mode)) (iota n))) (iota n))
              (list (make-list n 'mode)))))
(define (mode-space sites roles)
  ;; Cartesian products of literal controls. Boolean complements are
  ;; possible even when the caller supplies just one of the two.
  (define (extend rs args)
    (if (null? rs) '(())
        (let ([rest (extend (cdr rs) (map cdr args))])
          (if (eq? 'number (car rs)) rest
              (let* ([values (map car args)]
                     [literals (cond [(for-all boolean? values) '(#t #f)]
                                     [(for-all exact-real? values) (list (car values))]
                                     [else '()])])
                (apply append (map (lambda (v) (map (lambda (xs) (cons v xs)) rest)) literals)))))))
  (extend roles sites))
(define (learn-function task)
  (let ([sites (cdr task)])
    (and (<= (length (car sites)) 3)
         (exists
           (lambda (rs)
             (let* ([all (mode-space sites rs)]
                    [modes (filter pair? (subsets all))]
                    [candidates (if (memq 'number rs) '((0) (0 1) (0 1 -1) (0 1 -1 2)) '((0)))])
               (exists
                 (lambda (pts)
                   (exists (lambda (ms) (check-proposal task
                                           (list 'responses rs ms pts (interpolation-basis pts))))
                           modes))
                 candidates)))
           (roles (length (car sites)))))))

;; Label the abstract control graph by ordinal observations. Enumerate
;; interpretations in increasing memory and check each transition. A
;; failed assignment produces a symbolic counterexample, not a test score.
(define (assignments n width)
  (if (= n 0) '(())
      (let ([tails (assignments (- n 1) width)])
        (apply append (map (lambda (x) (map (lambda (ys) (cons (+ x 1) ys)) tails))
                           (iota width))))))
(define (learn-events task)
  (exists
    (lambda (role)
      (let ([graph (attempt-rule (lambda () (event-derive task role)))])
        (and graph
             (let ([n (length (caddr graph))])
               (and (<= n 4)
                    (exists
                      (lambda (labels)
                        (let* ([rows (map (lambda (i next)
                                            (list i (if next (list 'old next) 'head) (list 'old i)))
                                          labels (append (cdr labels) '(#f)))]
                               [proposal (cons 'events rows)])
                          (guard (e [(discovery-miss? e)
                                     ((on-proposal) proposal 'reject (condition-message e) (condition-irritants e))
                                     #f])
                            (check-event-rows graph rows)
                            (check-proposal task proposal))))
                      (assignments n n)))))))
    '(mode clock)))

;; Close the learned update circuit under dependency-closed projections.
;; Reusing fewer observations requires rechecking the target program.
(define (closed-projections lesson)
  (if (eq? 'events (car lesson))
      (let loop ([rows (cdr lesson)])
        (if (null? rows) '() (cons (cons 'events rows) (loop (cdr rows)))))
      (list lesson)))
(define (teach-one src)
  (or (attempt-rule
        (lambda ()
          (let* ([task (teaching-task src)] [lesson (or (learn-function task) (learn-events task))])
            (if lesson (closed-projections lesson) '())))) '()))
(define (teach programs)
  (fold-left (lambda (rules program) (append rules (teach-one program))) '() programs))
