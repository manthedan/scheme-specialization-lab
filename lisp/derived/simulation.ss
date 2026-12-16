;; Existential skip/take searches. Partition calls by remaining takes.
;; A representative may replace another exactly when it can match
;; every move of the latter. Use the inferred order to join competing
;; successors. #f denotes an unreachable partition, never a numeric key.
(define (simulation-code size initial guard step merge)
  (define slots (map slot-name (iota (sub1 size))))
  (define prior (cons initial slots))
  (define (at e x) (derive-subst e (list (cons 'z x) '(arg . item))))
  (define (enabled x)
    (let ([test (at guard x)])
      (if (symbol? x) `(if ,x ,test #f) test)))
  (define (advance x y)
    (let ([v (at step x)])
      `(if ,(enabled x) (if ,y (,merge ,v ,y) ,v) ,y)))
  (define body
    `(if (null? xs) #f
         (let ((item (car xs)))
           (if ,(enabled (car (last-pair prior))) #t
               (walk (cdr xs) ,@(map advance (list-head prior (sub1 size)) slots))))))
  `(lambda (input)
     ((rec walk (xs) ,(fold-right (lambda (x e) `(lambda (,x) ,e)) body slots))
      input ,@(make-list (length slots) #f))))

(define (derive-simulation defs)
  (define (unfold root)
    (derive-unfold defs (car defs) (list root 'z 'n)
      (lambda (f vs)
        (derive-require (equal? (car vs) '#(tail)) "unrelated skip/take cursor")
        (cons 'move (cdr vs))) derive-project))
  (derive-require (equal? (derive-signature defs) '(3 1)) "expected a bounded search")
  (let* ([entry (cadr defs)] [call (caddr entry)] [empty (unfold '#(nil))] [body (unfold '#(xs))])
    (derive-require (and (derive-form? call (caar defs) 3) (eq? (cadr call) (caadr entry))
                         (exact-real? (caddr call)) (integer? (cadddr call)) (exact? (cadddr call))
                         (<= 1 (cadddr call) 16)
                         (equal? empty '(if (= n 0) #t #f))
                         (derive-form? body 'if 3) (equal? (list-head body 3) '(if (= n 0) #t)))
                    "expected a count-down accepting at zero")
    (let ([choice (cadddr body)])
      (derive-require (and (derive-form? choice 'if 3)
                           (equal? (list-head choice 3) '(if (move z n) #t)))
                      "expected skip alternative")
      (let ([take (cadddr choice)])
        (derive-require (and (derive-form? take 'if 3) (eq? (cadddr take) #f)
                             (derive-form? (caddr take) 'move 2)
                             (equal? (caddr (caddr take)) '(- n 1)))
                        "expected guarded take")
        (let ([guard (rel-replace (cadr take) 'item 'arg)]
              [step (rel-replace (cadr (caddr take)) 'item 'arg)])
          (derive-require (and (eq? (rel-type guard) 'bool) (eq? (rel-type step) 'key))
                          "unsupported guard or successor")
          (let* ([proof (rel-simulation guard step)] [rel (car proof)]
                 [merge (cond [(memq '< rel) 'min] [(memq '> rel) 'max] [else #f])])
            (derive-require (and merge (memq '= rel)) "incomparable candidates")
            (derived-plan 'simulation defs
              (list (list 'guard guard) (list 'successor step) (list 'simulates rel)
                    (list 'eliminations (cadr proof)) (list 'merge merge)
                    (list 'partitions (cadddr call)))
              (simulation-code (cadddr call) (caddr call) guard step merge))))))))
