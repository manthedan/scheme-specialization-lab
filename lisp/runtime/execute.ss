;; Prepare an ordinary guest program. Identify the worker entry by the
;; identity of its body in the elaborated term, never by a function name.
(define-record-type live-site (fields model program body suffix))
(define-record-type live-version (fields proof code slow))
(define-record-type live-result
  (fields value tape steps entries probes builds switches inferred fallbacks reports residual))
(define on-live-switch (make-parameter #f))

(define (prepare-live source)
  (let* ([model (read-branches source)] [defs (branch-model-defs model)]
         [term (core (struct-original defs))]
         [body (fold-left (lambda (f _) (cadddr f)) (caddr term) (cadar defs))])
    (unless (and (eq? (branch-model-mode model) 'sum)
                 (for-all (lambda (v) (memq v (free body))) (cadar defs)))
      (branch-bad "expected a path sum with live worker arguments" source))
    (make-live-site model term body (caadar defs))))

(define (live-start site xs)
  (start-core (list 'app (live-site-program site) (list 'quote xs)) '()))

;; The generated core has only the current tuple and suffix free. Guard
;; each future element when it arrives. On a type miss replay this pure
;; subtree with the original entry values, never its caller's effects.
(define (live-code model proof)
  (define moments (live-proof-moments proof))
  (define vars (branch-model-vars model))
  (define init
    (fold-right (lambda (p rest) (list 'cons (poly-code p values) rest))
                ''() (moments-basis moments)))
  (define worker (cadar (cadr (struct-original (branch-model-defs model)))))
  ;; Build the slow call separately so it has a distinct entry point and
  ;; cannot trigger another switch at the same guard failure.
  (define slow (core `(,worker suffix ,@vars)))
  (define loop-code
    (core `(let ((push ,(moment-step model moments)))
             ((rec fold (xs)
                (lambda (state)
                  (if (null? xs) ,(if (null? (moments-basis moments)) 0 '(car state))
                      (if (if (pair? xs) (whole? (car xs)) #f)
                          (fold (cdr xs) (push (car xs) state))
                          (retry state)))))
              suffix ,init))))
  ;; Pass a thunk to keep the fallback out of the successful loop body.
  (make-live-version proof
    (list 'app (list 'fun #f 'retry loop-code) (list 'fun #f 'ignored slow))
    slow))

(define (live-description model proof)
  (let* ([space (live-proof-space proof)] [m (live-proof-moments proof)]
         [names (map cons (branch-model-vars model) (branch-model-names model))]
         [pretty (lambda (p) (poly-code p (lambda (v) (lookup v names))))])
    (list (cons 'coordinates (live-project space (branch-model-names model)))
          (cons 'invariant
                (filter values
                  (map (lambda (name p) (and (not (eq? name (pretty p))) (list '= name (pretty p))))
                       (branch-model-names model) (live-space-expressions space))))
          (cons 'basis (map pretty (moments-basis m)))
          (list 'step (moment-step model m)))))

;; For any one suffix, composition of the verified linear transfers
;; followed by projection is a linear functional L on initial moments.
;; Keep a basis of (m, L(m)). Reducing (m', 0) gives (0, -L(m')) iff
;; m' is in the span. A sample also witnesses that all item guards passed.
(define-record-type live-samples (fields version suffix rows code))
(define-record-type live-pending (fields continuation samples features))
(define (live-features model proof point)
  (let ([env (map cons (branch-model-vars model) point)])
    (map (lambda (p) (live-eval p env)) (moments-basis (live-proof-moments proof)))))
(define (live-interpolate rows features)
  (let reduce ([r (fold-left live-eliminate (append features '(0)) rows)])
    (cond [(null? (cdr r)) (- (car r))]
          [(zero? (car r)) (reduce (cdr r))]
          [else #f])))

;; Each invocation gets a bounded, private cache. A failed symbolic search
;; means keep interpreting. A positive hit requires the entire entry guard.
(define (live-execute site start mode handler budget)
  (define model (live-site-model site))
  (define versions '())
  (define misses '())
  (define reports '())
  (define probes 0)
  (define entries 0)
  (define switches 0)
  (define inferred 0)
  (define fallbacks 0)
  ;; One suffix per execution. Guest lists are immutable. Drop the cache
  ;; across external requests. The generated and fallback workers are pure.
  (define samples #f)
  (define pending #f)
  (define residual #f)
  (define (observe! value)
    (let* ([s (live-pending-samples pending)]
           [v (live-samples-version s)]
           [row (append (live-pending-features pending) (list value))]
           [rows (live-extend (live-samples-rows s) row)]
           [body (live-answer-body model (live-version-proof v) rows)])
      (when body (set! residual (list 'lambda '(x) body)))
      (set! samples (make-live-samples v (live-samples-suffix s) rows (and body (core body))))
      (set! pending #f)))
  (define (infer v xs point k)
    (let* ([same (and samples (eq? v (live-samples-version samples))
                      (eq? xs (live-samples-suffix samples)))]
           [code (and same (live-samples-code samples))]
           [features (and (not code) (live-features model (live-version-proof v) point))]
           [value (and same (not code) (live-interpolate (live-samples-rows samples) features))])
      (cond
        [code
         (set! inferred (+ 1 inferred))
         (ev code (list (cons 'x point)) k)]
        [value (set! inferred (+ 1 inferred)) (ret value k)]
        [else
         (set! pending (make-live-pending k (if same samples (make-live-samples v xs '() #f)) features))
         #f])))
  (define (probe point)
    (set! probes (+ probes 1))
    (guard (ex [(discovery-miss? ex) #f])
      (let* ([space (live-hull model point)] [key (live-space-expressions space)])
        (and (not (member key misses))
             (guard (ex [(discovery-miss? ex) (set! misses (cons key misses)) #f])
               (let* ([proof (live-prove model point space 32)]
                      [v (live-code model proof)])
                 (set! versions (cons v versions))
                 (set! reports (cons (list entries point (live-description model proof)) reports))
                 v))))))
  (define (install state v xs point)
    (let* ([k (cadddr state)]
           [env (cons (cons 'suffix xs) (map cons (branch-model-vars model) point))]
           [next (ev (live-version-code v) env k)])
      (set! switches (+ 1 switches))
      (when (on-live-switch) ((on-live-switch) state next))
      next))
  (define (select state)
    (let* ([env (caddr state)] [xs (lookup (live-site-suffix site) env)])
      (set! entries (+ 1 entries))
      (and (pair? xs)
           (or (= entries 1) (memq mode '(switch adaptive)))
           (let ([point (map (lambda (v) (lookup v env)) (branch-model-names model))])
             (and (for-all exact-real? point)
                  (let ([v (or (find (lambda (v)
                                       (live-member? model (live-proof-space (live-version-proof v)) point))
                                     versions)
                               (and (< probes budget) (probe point)))])
                    (and v (or (and (eq? mode 'adaptive) (infer v xs point (cadddr state)))
                               (install state v xs point)))))))))
  (unless (and (memq mode '(plain static switch adaptive)) (fixnum? budget) (<= 0 budget))
    (error 'live-execute "bad mode or analysis budget" mode budget))
  (let loop ([s start] [steps 0] [tape '()])
    (case (car s)
      [(done) (make-live-result (cadr s) (reverse tape) steps entries probes
                               (length versions) switches inferred fallbacks (reverse reports) residual)]
      [(need)
       (set! samples #f)
       (let ([v (handler (cadr s) (caddr s))])
         (loop (answer s v) steps (cons (list (cadr s) (caddr s) v) tape)))]
      [else
       (when (and pending (eq? 'return (car s)) (eq? (caddr s) (live-pending-continuation pending)))
         (observe! (cadr s)))
       (let* ([term (and (eq? 'ev (car s)) (cadr s))]
              [next (and (not (eq? mode 'plain)) (eq? term (live-site-body site)) (select s))])
         (when (and term (exists (lambda (v) (eq? term (live-version-slow v))) versions))
           (set! pending #f)
           (set! fallbacks (+ fallbacks 1)))
         (loop (step (or next s)) (+ steps 1) tape))])))

(define (live-run source xs mode . budget)
  (let ([site (prepare-live source)])
    (live-execute site (live-start site xs) mode
      (lambda args (error 'live-run "unexpected request" args))
      (if (null? budget) 16 (car budget)))))
