;; A view represents F(rows,k) by a tuple of persistent indexes. Each
;; field has a seed and an update in terms of the OLD tuple. Its decoder
;; is an expression in the fields and 'wanted. Clients determine whether
;; to build once, or to interleave updates and probes over all suffixes.
(define (view-lookup view k) (derive-subst (caddr view) (list (cons 'wanted k))))
(define (view-code view fields client)
  (define slots (cadr view))
  (define (pack which) (derive-tuple (map which slots)))
  (define (unpack tuple)
    (map (lambda (s i) (list (car s) (derive-slot tuple i))) slots (iota (length slots))))
  (define fold? (eq? (car client) 'fold))
  (define init (pack cadr))
  (define next (pack caddr))
  ;; Do not project fields that the update never observed.
  (define used-fields (filter (lambda (b) (index-occurs? (car b) next)) fields))
  (define build
    `((rec build (xs)
        (if (null? xs) ,(if fold? `(cons ,(cadr client) ,init) init)
            (let ((state (build (cdr xs))) (item (car xs)) ,@used-fields
                  ,@(unpack (if fold? '(cdr state) 'state)))
              ,(if fold? `(cons ,(caddr client) ,next) next)))) input))
  (case (car client)
    [(fold) `(lambda (input) (car ,build))]
    [(batch)
     `(lambda (input) (lambda (requests)
        (let ((table ,build) ,@(unpack 'table))
          ((rec answer (qs)
             (if (null? qs) '()
                 (cons ,(view-lookup view '(car qs)) (answer (cdr qs))))) requests))))]
    [(whole) `(lambda (input) (let ((table ,build) ,@(unpack 'table)) ,(cadr client)))]))

(define (view-bonus term old)
  (and (derive-form? term '+ 2)
       (cond [(equal? old (cadr term)) (caddr term)]
             [(equal? old (caddr term)) (cadr term)] [else #f])))

;; Split a half-line contribution a(x)*k+b(x) into the two ordered
;; sums of its coefficients. A closed half-line is the complement of
;; the opposite open one, so no assumptions about integer keys are needed.
(define (range-view eqs old)
  (define bonus (view-bonus (cadr eqs) old))
  (derive-require (and (equal? 0 (car eqs)) (derive-form? bonus 'if 3)) "expected a guarded sum")
  (let* ([test (cadr bonus)]
         [neg? (and (derive-form? test 'if 3) (equal? (cddr test) '(#f #t)))]
         [cmp (if neg? (cadr test) test)] [zero? (equal? (caddr bonus) 0)]
         [complement? (if neg? (not zero?) zero?)])
    (derive-require (and (derive-form? cmp '< 2) (or zero? (equal? (cadddr bonus) 0)))
                    "expected a strict or complemented half-line")
    (let* ([above? (eq? 'wanted (cadr cmp))]
           [pivot (if above? (caddr cmp) (cadr cmp))]
           [op (if above? 'sum-above 'sum-below)]
           [coeffs (derive-linear (if zero? (cadddr bonus) (caddr bonus)) 'wanted '(key value))]
           [slots '()])
      (define (coefficient t name total)
        (if (equal? 0 t) 0
            (let ([probe (list op name 'wanted)])
              (set! slots (cons (list name '(empty-ordered) `(ordered-add ,name ,pivot ,t)) slots))
              (if complement?
                  (begin (set! slots (cons (list total 0 (term+ total t)) slots))
                         (list '- total probe))
                  probe))))
      (derive-require (and (or above? (eq? (caddr cmp) 'wanted))
                           (local-term? pivot '(key value))) "query-dependent index key")
      (let* ([a (coefficient (car coeffs) 'slopes 'sa)]
             [b (coefficient (cadr coeffs) 'offsets 'sb)])
        (derive-require (pair? slots) "empty range update")
        (list 'range-moments slots (term+ (term* a 'wanted) b))))))

;; A sparse function with a common additive shift and one exceptional
;; coordinate. The added value may itself depend on the old value there.
(define (exception-view eqs)
  (define bonus (view-bonus (cadr eqs) '(read wanted)))
  (define pivot (and (derive-form? bonus 'if 3) (index-pivot (cadr bonus))))
  (derive-require (and pivot (local-term? pivot '(value)) (exact-real? (car eqs))
                       (or (equal? (cadr bonus) (list '= 'wanted pivot))
                           (equal? (cadr bonus) (list '= pivot 'wanted)))
                       (equal? 0 (caddr bonus))) "expected a point exception")
  (derive-require (not (index-occurs? 'wanted (cadddr bonus))) "query-dependent common shift")
  (let* ([body (cadddr bonus)]
         [term (struct-render body '((value . value))
                 (lambda (k)
                   (derive-require (equal? k pivot) "expected a read at the exception")
                   `(+ offset (hash-get patches ,pivot 0))))])
    (list 'point-exception
          `((offset ,(car eqs) (+ offset ,term))
            (patches (empty-hash) (hash-put patches ,pivot (- (hash-get patches ,pivot 0) ,term))))
          '(+ offset (hash-get patches wanted 0)))))

(define (point-view defs bool?)
  (define eqs (apply index-equations (list (car defs)) 'number (if bool? '(#t) '())))
  (define step (cadr eqs))
  (define key (index-pivot step))
  (derive-require (and key (local-term? key '(value))) "expected an equality pivot")
  (let ([hit (index-case step key #t)] [miss (index-case step key #f)])
    (if bool?
        (begin
          (derive-require (and (eq? (car eqs) #f) (eq? hit #t) (equal? miss '(prior))) "not membership")
          (list 'suffix-set `((seen (empty-set) (set-add seen ,key))) '(set-has? seen wanted)))
        (begin
          (derive-require (and (exact-real? (car eqs)) (eq? miss 'old) (local-term? hit '(old value)))
                          "not a point update")
          (list 'point-view
                `((counts (empty-hash)
                    (hash-put counts ,key ,(derive-subst hit `((old hash-get counts ,key ,(car eqs)))))))
                `(hash-get counts wanted ,(car eqs)))))))

;; Resolve a lookup at a single next suffix, possibly inside a list-valued
;; fold. Recognize a fixed starting parameter as an observation after build.
(define (suffix-view-client defs view)
  (define entry (suffix-entry defs))
  (define (one root)
    (derive-unfold defs (cadr defs) (list root)
      (lambda (f args)
        (derive-require (equal? (car args) '#(tail)) "query on non-tail")
        (if (eq? f (cadr defs)) '(car state)
            (begin (derive-require (local-term? (cadr args) '(item)) "nonlocal query")
                   (view-lookup view (cadr args)))))
      derive-project))
  (if entry (list 'whole (view-lookup view (cadr entry)))
      (let ([seed (one '#(nil))] [step (one '#(xs))])
        (derive-require (exists (lambda (slot) (index-occurs? (car slot) step)) (cadr view))
                        "caller does not observe the index")
        (list 'fold (if (equal? seed '#(nil)) ''() seed) step))))

;; The two cursors start equal. One shrinks while the other is an
;; invariant argument, so its index and its length can be hoisted.
(define (invariant-view-client defs view)
  (define scan (cadr defs))
  (define entry (caddr defs))
  (define input (caadr entry))
  (define (unfold root)
    (derive-unfold defs scan (list root '#(all))
      (lambda (f vs)
        (cond [(eq? f scan)
               (derive-require (equal? vs '(#(tail) #(all))) "argument is not invariant")
               '(walk (cdr xs))]
              [(and (eq? f (car defs)) (equal? (car vs) '#(all))
                    (local-term? (cadr vs) '(item size)))
               (view-lookup view (cadr vs))]
              [else (rec-reject "expected a lookup in the invariant list" vs)]))
      (lambda (op v)
        (if (and (eq? op 'length) (equal? v '#(all))) 'size (derive-project op v)))))
  (derive-require (equal? (caddr entry) (list (car scan) input input)) "expected aliased cursors")
  (let* ([base (unfold '#(nil))] [step (unfold '#(xs))]
         [sized? (or (index-occurs? 'size base) (index-occurs? 'size step))])
    (derive-require (index-occurs? 'counts step) "no invariant observation")
    (list (if sized? (list (car view) (cons '(size 0 (+ size 1)) (cadr view)) (caddr view)) view)
          `(whole ((rec walk (xs) (if (null? xs) ,base (let ((item (car xs))) ,step))) input)))))

(define (derive-suffix-view defs)
  (define (numeric)
    (let ([eqs (suffix-equations (list (car defs)) #f)])
      (or (derive-try (lambda () (range-view eqs '(read wanted))))
          (derive-try (lambda () (saving-view eqs))) (exception-view eqs))))
  (let* ([inv? (equal? (derive-signature defs) '(2 2 1))]
         [pair (cond [inv? (invariant-view-client defs (point-view defs #f))]
                     [else
                      (derive-require (equal? (derive-signature defs) '(2 1)) "expected a suffix client")
                      (let ([view (or (derive-try numeric) (point-view defs #t))])
                        (list view (suffix-view-client defs view)))])]
         [view (car pair)] [client (cadr pair)])
    (derived-plan 'indexed-view defs (list view client)
                  (view-code view '((value item)) client))))

(define (derive-batch-view defs)
  (derive-require (equal? (derive-signature defs) '(2)) "expected one definition")
  (let* ([view (range-view (index-equations defs 'pair) 'old)]
         [client '(batch)])
    (derived-plan 'indexed-view defs (list view client)
                  (view-code view '((key (car item)) (value (cdr item))) client))))

;; Change coordinates for minimum-cost chains. If skipping an item
;; costs c and taking it costs nothing, let S be the all-skip cost.
;; S - F(k) is the best saving among keys >= k, initially zero.
(define (saving-view eqs)
  (define step (cadr eqs))
  (derive-require (and (exact-real? (car eqs)) (derive-form? step 'if 3)) "expected guarded minimum")
  (let* ([test (cadr step)] [skip (caddr step)] [take (cadddr step)]
         [c (view-bonus skip '(read wanted))])
    (derive-require (and c (local-term? c '(value)) (derive-form? test '< 2)
                         (eq? 'wanted (caddr test)) (local-term? (cadr test) '(value))
                         (equal? take `(min ,skip (read ,(cadr test)))))
                    "not a closed savings equation")
    (let* ([k (cadr test)]
           [gain (term+ c `(max (peak-above peaks ,k) (hash-get ties ,k 0)))])
      (list 'savings
            `((total ,(car eqs) (+ total ,c))
              (peaks (empty-ordered) (ordered-raise peaks ,k ,gain))
              (ties (empty-hash) (hash-put ties ,k (max (hash-get ties ,k 0) ,gain))))
            '(- total (max (peak-above peaks wanted) (hash-get ties wanted 0)))))))

;; A point update may observe the following record. Analyze the last
;; and non-last constructors separately, so projecting next is safe.
(define (derive-neighbor-view defs)
  (define (one root last?)
    (define (project op v)
      (cond [(equal? v '#(tail))
             (case op [(null?) last?] [(pair?) (not last?)]
                   [(car) (derive-require (not last?) "unsafe lookahead") '#(next)]
                   [else (rec-reject "unsupported lookahead" op)])]
            [(equal? v '#(xs)) (if (eq? op 'car) '#(entry) (derive-project op v))]
            [(or (equal? v '#(entry)) (equal? v '#(next)))
             (derive-require (memq op '(car cdr)) "expected record field")
             (if (equal? v '#(entry)) (if (eq? op 'car) 'key 'value)
                 (if (eq? op 'car) 'next-key 'next-value))]
            [else (derive-project op v)]))
    (derive-unfold defs (car defs) (list root 'wanted)
      (lambda (f vs) (derive-require (equal? vs '(#(tail) wanted)) "changed the query") 'old)
      project))
  (define (update last?)
    (let ([e (one '#(xs) last?)])
      (derive-require (local-term? e '(key value next-key next-value wanted old)) "nonlocal update")
      (derive-require (equal? (index-case e 'key #f) 'old) "updates more than one point")
      (let ([hit (index-case e 'key #t)])
        (derive-require (local-term? hit '(key value next-key next-value old)) "unresolved key")
        (derive-subst hit '((next-key car (car (cdr xs))) (next-value cdr (car (cdr xs))))))))
  (derive-require (equal? (derive-signature defs) '(2)) "expected a binary scan")
  (let* ([base (one '#(nil) #t)] [last (update #t)] [middle (update #f)])
    (derive-require (and (exact-real? base) (not (equal? last middle))) "no lookahead needed")
    (let ([view (list 'adjacent-point
                      `((counts (empty-hash)
                                (let ((old (hash-get counts key ,base)))
                                  (hash-put counts key (if (null? (cdr xs)) ,last ,middle)))))
                      `(hash-get counts wanted ,base))])
      (derived-plan 'indexed-view defs view
                    (view-code view '((key (car item)) (value (cdr item))) '(batch))))))
