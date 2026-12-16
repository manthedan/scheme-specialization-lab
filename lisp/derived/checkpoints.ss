;; A first-hit query identifies a suffix by the first occurrence of a
;; key. Replace the suffix itself by what the caller can observe there:
;; the answer on its tail, or the length of the tail for a distance.
(define (derive-checkpoints defs)
  (define helper (car defs))
  (define distance? (= 3 (length (cadr helper))))
  (define (seek root)
    (derive-unfold defs helper (cons root (if distance? '(wanted pos) '(wanted)))
      (lambda (f args)
        (derive-require (and (equal? (car args) '#(tail)) (eq? (cadr args) 'wanted))
                        "changing search key")
        (if distance? (list 'forward (caddr args)) 'forward))
      derive-project))
  (derive-require (member (derive-signature defs) '((2 1) (2 1 1) (3 1) (3 1 1)))
                  "expected one search, one traversal and optional readout")
  (let* ([step (seek '#(xs))] [miss (seek '#(nil))] [worker (cadr defs)])
    (define (finish)
      (if (= 2 (length defs)) 'answer
          (derive-unfold defs (caddr defs) '(#(xs))
            (lambda (f args)
              (derive-require (and (eq? f worker) (equal? args '(#(xs)))) "expected a scalar readout")
              'answer)
            (lambda (op arg) (rec-reject "readout inspects original" op)))))
    (derive-require (and (derive-form? step 'if 3) (derive-form? (cadr step) '= 2)
                         (equal? (caddr step) (if distance? 'pos '#(xs)))
                         (if distance?
                             (and (exact-real? miss) (derive-form? (cadddr step) 'forward 1))
                             (and (equal? miss '#(nil)) (eq? (cadddr step) 'forward))))
                    "not a first-occurrence scan")
    (let* ([test (cadr step)] [key (if (eq? (cadr test) 'wanted) (caddr test) (cadr test))]
           [affine (and distance? (derive-linear (cadr (cadddr step)) 'pos '()))]
           [query #f])
      (define (client root found?)
        (define (project op v)
          (if (equal? v '#(hit))
              (case op [(null?) (not found?)] [(pair?) found?]
                    [(cdr) (derive-require found? "unguarded hit") '#(after)]
                    [else (rec-reject "unsupported observation of suffix" op)])
              (derive-project op v)))
        (define (invoke f args)
          (cond [(eq? f worker)
                 (cond [(equal? args '(#(tail))) 'old] [(equal? args '(#(after))) 'saved]
                       [else (rec-reject "unrelated recursive call" args)])]
                [else
                 (derive-require (and (equal? (car args) '#(tail))
                                      (local-term? (cadr args) '(item))
                                      (or (not query) (equal? query (cadr args))))
                                 "expected a common query on the tail")
                 (set! query (cadr args))
                 (if distance?
                     (begin (derive-require (local-term? (caddr args) '(item)) "nonlocal position")
                            (if found?
                                (term+ (caddr args) (term* (cadr affine) '(- size (+ saved 1))))
                                miss))
                     '#(hit))]))
        (derive-unfold defs worker (list root) invoke project))
      (derive-require (and (memq 'wanted (cdadr step)) (local-term? key '(item))
                           (or (not distance?) (equal? (car affine) 1)))
                      "expected a fixed equality key and constant stride")
      (let* ([seed (client '#(nil) #f)] [no (client '#(xs) #f)] [yes (client '#(xs) #t)]
             [readout (finish)])
        (derive-require (and (exact-real? seed) query (local-term? no '(item old))
                             (local-term? yes '(item old saved size)) (index-occurs? 'saved yes)
                             (local-term? readout '(answer))) "unsupported snapshot read")
        (derived-plan 'checkpoints defs (list key query seed no yes readout)
          `(lambda (input)
             (let ((answer
                    (car ((rec build (xs)
                            (if (null? xs) (cons ,seed (cons 0 (empty-hash)))
                                (let ((item (car xs)) (t (build (cdr xs))) (old (car t))
                                      (size (car (cdr t))) (table (cdr (cdr t)))
                                      (saved (hash-get table ,query '())))
                                  (cons (if (null? saved) ,no ,yes)
                                        (cons (+ 1 size) (hash-put table ,key ,(if distance? 'size 'old)))))))
                          input))))
               ,readout)))))))
