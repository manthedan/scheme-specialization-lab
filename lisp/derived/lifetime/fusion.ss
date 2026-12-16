;; Compose two opposite flows. A forward recursion carries its scalar
;; argument into its child. On return the child can supply a suffix
;; observation to both the parent and that parent's caller. Discover
;; how far across a return the helper's result has to survive.
(define (life-fusion defs)
  (define (helper many?)
    (define (project op v)
      (if (equal? v '#(tail))
          (case op [(null?) (not many?)] [(pair?) many?]
                [else (rec-reject "extra suffix read" v)])
          (derive-project op v)))
    (derive-unfold defs (car defs) '(#(xs))
      (lambda (f args)
        (derive-require (equal? args '(#(tail))) "helper did not advance")
        'right) project))
  (define (scan root)
    (define (call f args)
      (cond [(eq? f (car defs))
             (cond [(equal? args '(#(xs))) 'here] [(equal? args '(#(tail))) 'right]
                   [else (rec-reject "nonlocal read" args)])]
            [else
             (derive-require (and (equal? (car args) '#(tail)) (local-term? (cadr args) '(item left)))
                            "cyclic forward argument")
             (list 'child (cadr args))]))
    (derive-unfold defs (cadr defs) (list root 'left) call derive-project))
  (define (occurs? x t) (or (eq? x t) (and (pair? t) (exists (lambda (e) (occurs? x e)) (cdr t)))))
  (derive-require (equal? (derive-signature defs) '(1 2 1)) "expected two flows")
  (let* ([single (helper #f)] [many (helper #t)]
         [nil (derive-try (lambda () (derive-unfold defs (car defs) '(#(nil))
                                       (lambda _ (rec-reject "recursive nil" 'helper)) derive-project)))]
         [end (scan '#(nil))] [body (scan '#(xs))] [op (and (pair? body) (car body))]
         [entry (caddr defs)] [xs (caadr entry)] [start (caddr entry)]
         [fn (caadr defs)] [skip? (derive-form? start 'if 3)]
         [initial (if skip? (cadddr start) start)])
    (derive-require (and (memq op '(+ * min max cons))
                         (if (eq? op 'cons) (equal? end '#(nil)) (exact-real? end))
                         (local-term? many '(item right)) (occurs? 'right many)
                         (or (local-term? single '(item))
                             (and (local-term? single '(item right)) (exact-real? nil)))
                         (or (not skip?) (and (equal? (cadr start) (list 'null? xs))
                                             (or (exact-real? (caddr start)) (equal? (caddr start) xs))))
                         (derive-form? initial fn 2)
                         (equal? (cadr initial) (if skip? (list 'cdr xs) xs))
                         (or (exact-real? (caddr initial))
                             (and skip? (equal? (caddr initial) (list 'car xs)))))
                    "unknown boundary or invocation")
    (let* ([parts (segment-peel body op 'child)] [update (cadar parts)] [reward (cadr parts)]
           [uses-tail (occurs? 'right reward)] [uses-now (occurs? 'here reward)]
           [demand (life-offsets (append (if (occurs? 'right many) '(1) '()) (if uses-now '(0) '())))])
      (derive-require (and (or uses-now uses-tail) (or (not uses-tail) (exact-real? nil))
                           (local-term? reward '(here right item left))
                           (or (not (eq? op 'cons)) (equal? (caddr body) (car parts)))
                           (= 1 (length (life-field demand 'live-after)))) "cannot schedule delayed read")
      (let* ([unit (if (eq? op 'cons) ''() end)]
             [value (if (equal? single many) many `(if (null? (cdr xs)) ,single ,many))]
             [loop (life-rec 'walk '(xs left)
                     `(if (null? xs) (cons ,unit ,(if (exact-real? nil) nil 0))
                          (let ((item (car xs)) (child (walk (cdr xs) ,update))
                                (right (cdr child)) (here ,value))
                            (cons (,op ,reward (car child)) here))))]
             [run `(car (,loop ,(if skip? '(cdr input) 'input)
                               ,(if (exact-real? (caddr initial)) (caddr initial) '(car input))))])
        (life-plan defs 'live-return
          (list (list 'demand demand) (list 'singleton single) (list 'update many)
                (list 'forward update) (list 'read reward))
          `(lambda (input)
             ,(if skip? `(if (null? input) ,(if (eq? (caddr start) xs) 'input (caddr start)) ,run)
                  run)))))))
