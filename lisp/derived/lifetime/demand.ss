;; Invert a read of age d at t into a use of the producer at i+d.
;; A unary automaton recognizes the allowed ages. A state is live after
;; a step iff at least one *positive* continuation can still accept.
;; This is a backwards least fixed point, including cyclic read sets.
(define (life-field p k) (cadr (assq k p)))
(define (life-demand prefix cycle)
  (define bits (append prefix cycle))
  (define states (iota (length bits)))
  (define edges (append (cdr states) (list (length prefix))))
  (define (accept? s) (list-ref bits s))
  (define (delta s) (list-ref edges s))
  (define live
    (let loop ([old '()])
      (let ([next (filter (lambda (s) (let ([n (delta s)]) (or (accept? n) (memv n old)))) states)])
        (if (equal? old next) old (loop next)))))
  ;; Two ages share storage if no future query can distinguish them.
  (define classes
    (let refine ([colors (map (lambda (b) (if b 1 0)) bits)])
      (let* ([pairs (map (lambda (s) (cons (accept? s) (list-ref colors (delta s)))) states)]
             [next (map (lambda (pair) (find (lambda (s) (equal? pair (list-ref pairs s))) states))
                        pairs)])
        (if (equal? next colors) next (refine next)))))
  (define last-use
    (if (exists values cycle) 'unbounded
        (fold-left max -1 (filter accept? states))))
  (list (list 'reads bits) (list 'advance edges) (list 'live-after live)
        (list 'classes classes) (list 'last-use last-use)))
(define (life-offsets offsets)
  (derive-require (and (pair? offsets) (for-all (lambda (i) (and (integer? i) (<= 0 i 64))) offsets))
                  "invalid read distances")
  (life-demand (map (lambda (i) (and (memv i offsets) #t)) (iota (add1 (apply max offsets)))) '(#f)))
(define (life-span width)
  (cond [(not width) (life-demand '() '(#t))]
        [(number? width) (life-offsets (iota width))]
        ;; Acceleration of the countdown in a bounded recursive fold.
        ;; The empty width is an empty reduction, handled at its entry.
        [else (list (list 'reads (list 'ages-below width))
                    (list 'advance '(+ age 1)) (list 'live-after (list '< '(+ age 1) width))
                    (list 'last-use (list '- width 1)))]))
(define (life-width proof)
  (let ([last (life-field proof 'last-use)])
    (cond [(number? last) (add1 last)] [(pair? last) (cadr last)] [else #f])))
(define (life-rec name args body)
  `(rec ,name (,(car args)) ,(fold-right (lambda (x b) (list 'lambda (list x) b)) body (cdr args))))
(define (life-drop xs n)
  (if (zero? n) xs (life-drop (list 'cdr xs) (sub1 n))))
(define (life-name prefix i) (string->symbol (format "~a~d" prefix i)))
(define (life-plan defs kind evidence code)
  (derived-plan kind defs evidence code))
