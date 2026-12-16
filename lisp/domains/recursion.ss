;; One symbolic constructor step. A suffix observation is total even
;; outside its original branch. Dropping past the end yields (), and a
;; missing head yields zero. Source accesses have already been proved safe.
(define (rec-root eqs)
  (let follow ([key (caar eqs)])
    (let ([body (cdr (assoc key eqs))])
      (if (and (pair? body) (eq? (car body) 'call) (zero? (caddr body)))
          (follow (cadr body))
          (list 'call key 0)))))

(define (rec-observation? e)
  (and (pair? e) (memq (car e) '(empty present head call))))
(define (rec-delta eqs obs)
  (define fuel 12000)
  (define (walk e)
    (set! fuel (- fuel 1))
    (when (negative? fuel) (rec-reject "symbolic unfolding budget exhausted" (caar eqs)))
    (if (not (pair? e)) e
        (case (car e)
          [(call)
           (if (zero? (caddr e)) (walk (cdr (assoc (cadr e) eqs)))
               (list 'call (cadr e) (- (caddr e) 1)))]
          [(empty present head)
           (if (zero? (cadr e))
               (case (car e) [(head) 'item] [(empty) #f] [(present) #t])
               (list (car e) (- (cadr e) 1)))]
          [(if)
           (let ([t (walk (cadr e))])
             (if (boolean? t) (walk (if t (caddr e) (cadddr e)))
                 (list 'if t (walk (caddr e)) (walk (cadddr e)))))]
          [(+ - * < = max min) (cons (car e) (map walk (cdr e)))]
          [else (rec-reject "invalid observation" e)])))
  (walk obs))

;; Interpret a row as a guest expression on a list. Saturating drops
;; avoid invalid accesses in observations hoisted out of a conditional.
(define (rec-observation-source row xs)
  (define (drop n)
    (let loop ([n n] [s xs])
      (if (zero? n) s
          (let ([v (gensym "suffix")])
            `(let ((,v ,s)) ,(loop (- n 1) `(if (null? ,v) '() (cdr ,v))))))))
  (define (emit t)
    (if (not (pair? t)) t
        (case (car t)
          [(call) (cons (caadr t) (cons (drop (caddr t)) (cdadr t)))]
          [(empty) `(null? ,(drop (cadr t)))]
          [(present) `(pair? ,(drop (cadr t)))]
          [(head) (let ([s (drop (cadr t))]) `(if (null? ,s) 0 (car ,s)))]
          [else (cons (car t) (map emit (cdr t)))])))
  (emit row))
(define (rec-witness-source defs row)
  (let ([xs (gensym "history")])
    `(lambda (,xs) (let ,(rec-bindings defs) ,(rec-observation-source row xs)))))
(define (rec-seed defs rows)
  (map (lambda (row) (guest-result (guest-call (rec-witness-source defs row) '()))) rows))

;; Close the set of old-list observations required by the updates.
;; Prefer a whole subexpression when one slot can replace multiple reads
;; and its own next value is already expressible. This can eliminate both
;; an emptiness flag and an otherwise unsafe second-tail projection.
(define (discover-recursive-summary source)
  (define defs (rec-definitions source))
  (define eqs (rec-equations defs))
  (define rows '())
  (define names '())
  (define (register! e)
    (when (>= (length rows) 64) (rec-reject "recursive summary exceeds 64 slots" e))
    (let ([name (slot-name (length rows))])
      (set! rows (append rows (list e)))
      (set! names (cons (cons e name) names))
      name))
  (define (available? t)
    (or (not (pair? t)) (assoc t names)
        (and (not (rec-observation? t)) (for-all available? (cdr t)))))
  (define (old-only? t)
    (cond [(rec-observation? t) #t] [(pair? t) (for-all old-only? (cdr t))]
          [else (not (eq? t 'item))]))
  (define (factor t)
    (cond [(not (pair? t)) t]
          [(assoc t names) => cdr]
          [(rec-observation? t) (register! t)]
          [(and (old-only? t) (not (available? t)) (available? (rec-delta eqs t)))
           (register! t)]
          [else
           ;; Slot numbering follows source order, independent of the
           ;; host Scheme's order of argument evaluation.
           (cons (car t) (let loop ([args (cdr t)])
                           (if (null? args) '()
                               (let ([x (factor (car args))]) (cons x (loop (cdr args)))))))]))
  (register! (rec-root eqs))
  (let close ([i 0] [updates '()])
    (if (= i (length rows))
        (vector 'recursive-summary defs rows (reverse updates) 's0 (rec-seed defs rows))
        (let ([u (factor (rec-delta eqs (list-ref rows i)))])
          (close (+ i 1) (cons u updates))))))

(define (recursive-plan? p) (eq? (vector-ref p 0) 'recursive-summary))
(define (summary-original-source p)
  (if (memq (vector-ref p 0) '(recursive-summary finite-summary)) (recursive-batch-source (vector-ref p 1))
      (batch-source (vector-ref p 1))))
;; A complete guest implementation for an arbitrary input list. The
;; recursive call occurs once and the old tuple dies after the step.
(define (summary-program p)
  `(let ((push ,(summary-step-source p))
         (readout ,(summary-read-source p)))
     (lambda (xs)
       (readout ((rec loop (ys)
                   (if (null? ys) ',(summary-empty p)
                       (push (car ys) (loop (cdr ys))))) xs)))))

;; Check a proposed factorization without repeating the slot search.
;; Interpret the empty witnesses in the CEK. For the inductive step,
;; replace each slot by its old-list meaning and compare syntax with a
;; single unfold on (cons item xs). This trusts parsing and unfolding.
(define (verified-recursive-updates? plan)
  (guard (ex [else #f])
    (let* ([defs (vector-ref plan 1)] [eqs (rec-equations defs)]
           [rows (summary-basis plan)] [env (map cons (summary-slots plan) rows)])
      (define (instantiate e)
        (cond [(or (exact-real? e) (boolean? e) (eq? e 'item)) e]
              [(symbol? e) (lookup e env)]
              [(and (pair? e) (memq (car e) '(if + - * < = min max)))
               (cons (car e) (map instantiate (cdr e)))]
              [else (rec-reject "unexpected update form" e)]))
      (and (eq? 's0 (summary-query plan))
           (equal? (car rows) (rec-root eqs))
           (= (length rows) (length (summary-updates plan)))
           (for-all (lambda (row u) (equal? (instantiate u) (rec-delta eqs row)))
                    rows (summary-updates plan))
           (equal? (summary-empty plan) (rec-seed defs rows))))))

;; A helper can have a smaller input domain than the public function.
;; Supply a neutral witness for the empty suffix only after checking
;; that every call site, including recursive ones, excludes it.
(define (discover-partial-helper source)
  (define defs (rec-definitions source))
  (unless (and (= 2 (length defs)) (= 1 (length (cadar defs))))
    (rec-reject "expected a unary helper" source))
  (let ([name (caar defs)] [arg (caadar defs)])
    ;; Definitions have already undergone let lowering. Reparse the
    ;; original syntax with the guard inserted to avoid lowering twice.
    (unless (and (eq? (car source) 'begin) (eq? (caadr source) 'define))
      (rec-reject "expected ordinary Scheme definitions" source))
    (let ([guarded `(begin (define (,name ,arg) (if (null? ,arg) 0 ,(caddr (cadr source))))
                            ,(caddr source))])
      (rec-equations (rec-definitions guarded) name)
      (incrementalize guarded 'cons))))
