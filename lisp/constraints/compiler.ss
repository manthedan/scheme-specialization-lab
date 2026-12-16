(load "lisp/constraints/graph.ss")
(load "lisp/constraints/engine.scm")
(load "lisp/constraints/colour.scm")

;; Keep the plain DFS accessible through structural-original too.
;; Tabulate just the finite predicate for the guest, which lacks modulo.
(define (colour-reference graph k)
  (let* ([body (cddr (read-one "lisp/constraints/colour.scm"))]
         [defs (rec-definitions `(begin ,@(list-head body (- (length body) 1))) 3)]
         [neighbors (collection-perform 'list->array (list (vector->list graph)))])
    (list
      (list 'reference '(board)
            `(let ((size ,(vector-length graph)) (colours ,k)
                   (conflict? (lambda (i) (lambda (j) (bit-member? (array-ref ',neighbors i) j))))
                   ,@(rec-bindings defs))
               (car ,(car (last-pair body))))))))

(define (colour-baseline source board)
  (let ([g (colour-graph source)])
    (colour-search/count (vector-length g) (caddr (caddr source))
                         (lambda (i j) (bitwise-bit-set? (vector-ref g i) j)) board)))

(define (discover-cover source)
  (let* ([graph (colour-graph source)] [k (caddr (caddr source))]
         [c (derive-cover graph k (colour-cliques graph k))])
    (unless (verified-cover? source c) (rec-reject "invalid cover certificate" source))
    (vector 'cover (colour-reference graph k) c source)))

(define (cover-report p)
  (let ([c (vector-ref p 2)])
    (list 'cover (list 'cells (cover-n c)) (list 'colours (cover-k c))
          (list 'cliques (length (cover-groups c)))
          (list 'obligations (vector-length (cover-columns c)))
          (list 'assignments (vector-length (cover-bans c))))))

(define (cover-tables c)
  (let* ([k (cover-k c)] [size (* k (cover-n c))] [rs (iota size)])
    (list (cover-n c) k (cover-columns c) (cover-bans c) (cover-covers c)
          (list->vector (map singleton rs))
          (list->vector (map (lambda (r) (+ (modulo r k) 1)) rs))
          (- (singleton size) 1) (- (singleton (vector-length (cover-columns c))) 1))))

(define (cover-native p) (apply cover-engine (cover-tables (vector-ref p 2))))

;; Lower only our own kernel. The user's predicate never reaches eval.
(define (cover-program p)
  (define (lower e)
    (cond [(pair? e) (if (eq? 'quote (car e)) e (map lower e))]
          [(assq e '((let* . let) (vector-ref . array-ref) (fixnum? . whole?)
                     (bitwise-bit-count . bits-count) (bitwise-first-bit-set . bits-first)
                     (bitwise-bit-set? . bit-member?) (bitwise-ior . bits-or)
                     (bitwise-and . bits-and))) => cdr]
          [else e]))
  (define (constant name v)
    (list name (list 'quote (if (vector? v)
                                (collection-perform 'list->array (list (vector->list v))) v))))
  (let* ([form (read-one "lisp/constraints/engine.scm")]
         [tables (map constant (cdadr form) (cover-tables (vector-ref p 2)))]
         [defs (map (lambda (d) (list (caadr d) (cdadr d) (lower (unstage (caddr d)))))
                    (list-head (cddr form) (- (length (cddr form)) 1)))])
    `(let ,(append tables (rec-bindings defs))
       (lambda (board) (car (cdr (solve board 1 #f)))))))

;; A self-contained Chez file with no dependency on the compiler or VM.
(define (write-cover p path)
  (let ([c (vector-ref p 2)])
    (unless (verified-cover? (vector-ref p 3) c)
      (error 'write-cover "invalid cover certificate"))
    (call-with-output-file path
      (lambda (out)
        (pretty-print (read-one "lisp/constraints/engine.scm") out)
        (write `(define run-cover (cover-engine ,@(map (lambda (x) `',x) (cover-tables c)))) out)
        (newline out)
        (pretty-print '(define (solve board) (cadr (run-cover board 1 #f))) out)
        (pretty-print '(define (analyze board) (run-cover board 2 #t)) out))
      'replace)))
