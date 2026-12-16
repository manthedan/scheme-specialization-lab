;; Regex values describe whole strings. Evaluate them over the finite
;; transition monoid of a query DFA. Star takes a reachable-state closure.
(define (language? r)
  (or (string? r) (eq? r 'any)
      (and (list? r) (pair? r)
           (case (car r)
             [(star) (and (= (length r) 2) (language? (cadr r)))]
             [(cat or) (and (pair? (cdr r)) (for-all language? (cdr r)))]
             [else #f]))))
(define (language-test op pattern language)
  (define n (string-length pattern))
  (define (step s c)
    (cond [(= s -1) -1] [(= s n) (if (eq? op 'prefix?) n -1)]
          [(and c (char=? (string-ref pattern s) c)) (+ s 1)]
          [else -1]))
  (define (star transfer initial)
    (let loop ([seen initial] [front initial])
      (if (null? front) seen
          (let ([more (filter (lambda (q) (not (memv q seen))) (transfer front))])
            (loop (append more seen) more)))))
  (define (go states r)
    (cond
      [(string? r)
       (fold-left (lambda (qs c) (union (map (lambda (s) (step s c)) qs)))
                  states (string->list r))]
      [(eq? r 'any)
       ;; From a nonterminal, an arbitrary character either advances
       ;; by one or reaches the rejecting sink.
       (star (lambda (qs)
               (apply union (map (lambda (q)
                                   (if (and (>= q 0) (< q n)) (list -1 (+ q 1))
                                       (list (step q #f)))) qs))) states)]
      [else
       (case (car r)
         [(or) (apply union (map (lambda (part) (go states part)) (cdr r)))]
         [(cat) (fold-left go states (cdr r))]
         [(star) (star (lambda (qs) (go qs (cadr r))) states)])]))
  (let ([ends (go '(0) language)])
    (cond [(not (memv n ends)) (make-proof #f)]
          [(for-all (lambda (q) (= q n)) ends) (make-proof #t)]
          [else #f])))
(define (regex-node op left right)
  (let ([tree (list op left right)]) (if (small-tree? tree 24) tree 'any)))
(define regular-domain
  (simple-domain 'regular
    (lambda (op args data env)
      (define (r x) (component x 'regular))
      (case op
        [(literal) (and (string? data) data)]
        [(text) (unless (language? data) (error 'text "invalid language" data)) data]
        [(read-file) 'any]
        [(string-append)
         (let ([a (r (car args))] [b (r (cadr args))])
           (and a b (if (and (string? a) (string? b)) (string-append a b)
                        (regex-node 'cat a b))))]
        [(prefix? string=?)
         (let ([a (r (car args))] [b (r (cadr args))])
           (cond [(and (string? a) b) (language-test op a b)]
                 [(and (eq? op 'string=?) a (string? b)) (language-test op b a)]
                 [else #f]))]
        [else #f]))
    (lambda (a b) (cond [(equal? a b) a] [(or (eq? a 'any) (eq? b 'any)) 'any]
                        [else (regex-node 'or a b)]))))
