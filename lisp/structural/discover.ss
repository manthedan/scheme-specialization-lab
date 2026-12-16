(load "lisp/structural/forget.ss")
;; For binary queries first try an unchanged scalar parameter. If that
;; fails, try two moving suffixes. Unary programs retain the older list
;; interpretation by default. Use discover-tree for an ambiguous input.
(define (discovery-miss? ex)
  (and (who-condition? ex) (eq? (condition-who ex) 'incrementalize)))
(load "lisp/branches/compiler.ss")
(load "lisp/constraints/compiler.ss")
(define (discover source)
  (define (try fs)
    (if (null? (cdr fs)) ((car fs) source)
        (guard (ex [(discovery-miss? ex) (try (cdr fs))]) ((car fs) source))))
  (cond
    [(colour-call? source) (discover-cover source)]
    [(not (recursive-source? source)) (incrementalize source 'cons)]
    [(guard (ex [(discovery-miss? ex) #f]) (struct-definitions source 2))
     (try (list discover-index (lambda (e) (discover-threshold e #t)) discover-grid))]
    [else (try (list (lambda (e) (incrementalize e 'cons)) discover-partial-helper discover-membership
                     discover-threshold discover-translations discover-moving-index discover-budget discover-frontier
                     discover-branches discover-tree))]))

;; For an indexed binary function the batch entry takes a list of
;; requests. Other plans preserve the original calling convention.
(define (plan-program p)
  (case (vector-ref p 0)
    [(cover) (cover-program p)]
    [(branches) (branch-program p)]
    [(frontier) (frontier-program p)]
    [(membership) (membership-program p)]
    [(threshold) (threshold-program p)]
    [(moving-index) (moving-index-program p)]
    [(translations) (translations-program p)]
    [(budget) (budget-program p)]
    [(index) (index-batch-program p)] [(grid) (grid-program p)]
    [(tree) (tree-program p)] [else (summary-program p)]))

(define (grid-overlaps p)
  ;; Candidate equalities between a two-step path and a single edge.
  ;; Guards can rule out some of the paths on a concrete input.
  (let ([edges (grid-dependencies p)])
    (apply append
      (map (lambda (a)
             (filter values
               (map (lambda (b)
                      (let ([ab (map + a b)])
                        (and (member ab edges) (list (list a b) ab))))
                    edges)))
           edges))))
(define (plan-report p)
  (case (vector-ref p 0)
    [(cover) (cover-report p)]
    [(branches) (branch-report p)]
    [(frontier) (list 'first-hit (list 'accept (vector-ref p 2))
                      (cons 'below-equal-above (vector-ref p 3)) (list 'hit (vector-ref p 5))
                      (list 'combine (vector-ref p 6)))]
    [(grid)
     (list 'suffix-grid (cons 'dependencies (grid-dependencies p))
           (cons 'overlaps (grid-overlaps p))
           (list 'cell (grid-cell p))
           (if (grid-diagonal? p) '(storage single-diagonal scalar)
               (list 'storage 'shorter-axis
                     (if (member '(1 1) (grid-dependencies p)) 'row+lag 'row))))]
    [(moving-index) (list 'moving-index (list 'shift (vector-ref p 2))
                          (list 'key (vector-ref p 3)) (list 'weight (vector-ref p 4)) (vector-ref p 5))]
    [(threshold) (list 'range (vector-ref p 2) (vector-ref p 3)
                       (list 'key (vector-ref p 4)) (list 'weight (vector-ref p 5))
                       (vector-ref p 6))]
    [(budget) (list 'interval (list 0 (vector-ref p 2)) (cons 'decrements (vector-ref p 3)) (vector-ref p 5))]
    [(translations) (list 'support (vector-ref p 2) (list 'target (vector-ref p 3))
                          (cons 'shifts (vector-ref p 4)))]
    [(membership) (append (list 'set (list 'key (vector-ref p 2)) (list 'update (vector-ref p 4)))
                          (if (= 7 (vector-length p)) (list (list 'caller (vector-ref p 6))) '()))]
    [(tree) (list 'tree (cons 'observations (tree-slots p))
                  (cons 'leaf (vector-ref p 3)) (cons 'branch (vector-ref p 4)))]
    [(index) (list (index-layout p) (list 'empty (vector-ref p 3))
                   (list 'exception-key (vector-ref p 4)) (list 'shift (vector-ref p 5))
                   (list 'exception-value (vector-ref p 6)))]
    [else (list (vector-ref p 0) (summary-basis p) (summary-updates p))]))
