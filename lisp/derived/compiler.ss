(load "lisp/derived/common.ss")
(load "lisp/derived/modes.ss")
(load "lisp/derived/lists.ss")
(load "lisp/derived/views.ss")
(load "lisp/derived/scans.ss")
(load "lisp/derived/segments.ss")
(load "lisp/derived/dominance.ss")
(load "lisp/derived/checkpoints.ss")
(load "lisp/derived/support.ss")
(load "lisp/derived/windows.ss")
(load "lisp/derived/lifetime/compiler.ss")
(define (derive-from-defs defs)
  (let ([rules
         (case (length (cadar (last-pair defs)))
           [(2) (list derive-mode-grid derive-batch-view derive-neighbor-view derive-windows)]
           [(1) (list derive-mode-tree derive-builder derive-suffix-view derive-segments
                      derive-groups derive-simulation derive-checkpoints derive-strip derive-box derive-windows)]
           [else '()])])
    (or (exists (lambda (rule) (derive-try (lambda () (rule defs)))) rules)
        (life-derive defs))))
(define (discover-derived src)
  (derive-from-defs (or (derive-try (lambda () (struct-definitions src 2)))
                        (struct-definitions src 1))))

;; These are consistency checks on data plans. Re-derive both the
;; observation equations and the guest program from the lowered source.
(define (verified-derived? p)
  (guard (ex [else #f])
    (and (vector? p) (= 4 (vector-length p))
         (equal? p ((if (life-kind? (vector-ref p 0)) life-derive derive-from-defs) (vector-ref p 1))))))
(define (derived-program p)
  (unless (verified-derived? p) (error 'derived-program "inconsistent derived plan"))
  (vector-ref p 3))
