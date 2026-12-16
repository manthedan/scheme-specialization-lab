(load "experiments.ss")
(define (example name)
  (discover (read-one (string-append "examples/" name ".scm"))))
(define grid (example "edit-distance"))
(define (codes s) (vector->list (text-vector s)))
(define (run-strings p a b) ((compile-grid p) (text-vector a) (text-vector b)))
(printf "Two-list recursion~%")
(pretty-print (plan-report grid))
(printf "kitten → sitting     ~a~%" (run-strings grid "kitten" "sitting"))
(printf "One call, disjoint inputs of length n. Both columns use the guest CEK.~%")
(printf "                 Transitions           Element comparisons~%")
(printf "   n       original     generated      original   generated~%")
(for-each
  (lambda (n)
    (let* ([xs (make-list n 1)] [ys (make-list n 2)]
           [a (measure (guest-call (structural-original grid) xs ys) morning '=)]
           [b (measure (guest-call (grid-program grid) xs ys) morning '=)])
      (assert (= (car a) (car b) n))
      (printf "~4d   ~12d  ~12d  ~12d~12d~%" n (cadr a) (cadr b) (caddr a) (caddr b))))
  '(2 3 4 5 6 7))
(for-each
  (lambda (name)
    (let ([p (example name)])
      (printf "~a, same inputs kitten and sitting   ~a~%" name (run-strings p "kitten" "sitting"))
      (pretty-print (plan-report p))))
  '("common-subsequence" "lattice-paths"))

;; Serialize a residual guest closure at a row boundary. It contains the
;; fixed second argument and the row, without the previously seen list.
(define target (codes "sitting"))
(define saved-row
  (fold-right (lambda (x row) (grid-push grid target x row)) (grid-seed grid target) (codes "itten")))
(checkpoint "out/row.img"
  (advance (start `(let ((push (,(grid-push-source grid) ',target))
                        (previous ',saved-row))
                   (lambda (item) (car (cdr (push item previous))))))))
(call-with-output-file "out/generated-grid.scm"
  (lambda (port) (pretty-print (grid-scheme grid) port)) 'replace)

(define tree-plan (example "tree-diameter"))
(printf "~%Tree observations~%")
(pretty-print (plan-report tree-plan))
(define (balanced-tree depth)
  (if (zero? depth) 1
      (cons (balanced-tree (- depth 1)) (balanced-tree (- depth 1)))))
(define (count-built f)
  (let ([n 0])
    (parameterize ([on-tree-build (lambda (_) (set! n (+ n 1)))])
      (let ([answer (f)]) (printf "  ~a nodes built, answer ~a~%" n (tree-answer answer)) answer))))
(define view (count-built (lambda () (tree-build tree-plan (balanced-tree 10)))))
(define edited (count-built (lambda () (tree-update view (make-list 10 'left) '(1 . 2)))))
(assert (eq? (vector-ref (tree-root view) 3) (vector-ref (tree-root edited) 3)))
(printf "  Unchanged right subtree shared with the original~%")

(printf "~%Keyed queries~%")
(for-each (lambda (s) (pretty-print (plan-report (example s)))) '("frequency" "by-key" "except"))
(define idx (example "except"))
(define records (map (lambda (n) (cons n (+ 1 n))) (iota 4096)))
(define saved (index-build idx records))
(define probes 0)
(define indexed
  (parameterize ([on-index-probe (lambda (_) (set! probes (+ probes 1)))])
    (index-query saved 0)))
(define original (measure (guest-call (structural-original idx) records 0) morning '=))
(assert (= indexed (car original)))
(printf "  ~a records indexed. One lookup visited ~a tree nodes, the rescan compared ~a keys.~%"
        (length records) probes (caddr original))
(define later (index-push saved '(0 . 17)))
(printf "  Change after adding 17 to category 0, for exclusions 0, 1 and a missing key   ~s~%"
        (map (lambda (k) (- (index-query later k) (index-query saved k))) '(0 1 4096)))
