(load "lisp/derived/refine/source.ss")
(load "lisp/derived/refine/trace.ss")
(load "lisp/derived/refine/search.ss")
(load "lisp/derived/refine/emit.ss")
(define (rf-analysis defs)
  (let* ([source (rf-source defs)] [eqs (car source)] [sites (cadr source)]
         [deps (rf-dependencies eqs)] [runs (rf-run-probes eqs deps)])
    (derive-require (and (pair? runs)
                         (exists (lambda (r) (>= (car r) (* 2 (length (cadr r))))) runs))
                    "no substantial overlap in bounded traces")
    (let ([jobs (rf-sites eqs sites deps runs)])
      (derive-require (pair? jobs) "no shared recursive calls")
      (list eqs (list (list 'dependencies deps) (list 'probes (length runs))
                      (list 'jobs jobs))))))
(define (derive-refinement defs)
  (let* ([a (rf-analysis defs)] [proof (cadr a)])
    (derived-plan 'refinement defs proof (rf-code (car a) (rf-field proof 'jobs)))))
(define (discover-refinement source) (derive-refinement (struct-definitions source 1)))

;; Boot from the ordinary guest procedure once. Small separating-set
;; problems are cheaper without memoization. No data from a particular
;; challenge is needed to build the optimized search kernel.
(define rf-boot
  (delay (parameterize ([rf-chooser (lambda (x) (rf-execute rf-raw x))])
           (discover-refinement rf-kernel))))
(define (rf-optimized) (vector-ref (force rf-boot) 3))
(define (rf-auto input)
  (rf-execute (if (> (length input) 15) (rf-optimized) rf-raw) input))
(rf-chooser rf-auto)
