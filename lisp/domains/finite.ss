;; Enumerate reachable predicate tuples and refine equivalence by
;; observable answer and successor classes. Input cells are exact.
(define (number-classes signatures)
  ;; vector-map may visit the last state first. Number in BFS order
  ;; explicitly so state zero is the class of the empty list.
  (let ([seen (make-hashtable equal-hash equal?)]
        [out (make-vector (vector-length signatures))])
    (do ([i 0 (+ 1 i)]) ((= i (vector-length out)) out)
      (let ([sig (vector-ref signatures i)])
        (unless (hashtable-contains? seen sig)
          (hashtable-set! seen sig (hashtable-size seen)))
        (vector-set! out i (hashtable-ref seen sig #f))))))
(define (finite-partition answers edges)
  (let loop ([labels (number-classes answers)])
    (let* ([sigs (vector-map
                   (lambda (a row)
                     (cons a (map (lambda (q) (vector-ref labels q)) row))) answers edges)]
           [next (number-classes sigs)])
      (if (equal? next labels) labels (loop next)))))
(define (predicate-graph closure items)
  (define seen (make-hashtable equal-hash equal?))
  (define nodes (make-vector 256))
  (define edges (make-vector 256))
  (define (intern! bits)
    (unless (hashtable-contains? seen bits)
      (let ([i (hashtable-size seen)])
        (when (>= i 256) (rec-reject "more than 256 reachable bit tuples" bits))
        (vector-set! nodes i bits)
        (hashtable-set! seen bits i)))
    (hashtable-ref seen bits #f))
  (define (move bits j)
    (define (eval-bit t)
      (cond [(boolean? t) t] [(integer? t) (list-ref bits t)]
            [else (eval-bit (if (eval-bit (cadr t)) (caddr t) (cadddr t)))]))
    (map (lambda (fs) (eval-bit (list-ref fs j))) (caddr closure)))
  (intern! (cadr closure))
  (let bfs ([i 0])
    (if (= i (hashtable-size seen))
        (let ([trim (lambda (v) (list->vector (list-head (vector->list v) i)))])
          (cons (trim nodes) (trim edges)))
        (begin
          (vector-set! edges i
            (let visit ([j 0])
              (if (= j (length items)) '()
                  (let ([q (intern! (move (vector-ref nodes i) j))])
                    (cons q (visit (+ j 1)))))))
          (bfs (+ 1 i))))))

;; Generate ordinary guest conditionals. Identical regions disappear,
;; including singleton tests at thresholds when either neighbour agrees.
(define (state-select values)
  (let loop ([vs values] [i 0])
    (cond [(for-all (lambda (x) (equal? x (car vs))) (cdr vs)) (car vs)]
          [else `(if (= s0 ,i) ,(car vs) ,(loop (cdr vs) (+ i 1)))])))
(define (cell-select cuts vs)
  (if (null? cuts) (car vs)
      (let* ([k (car cuts)] [a (car vs)] [b (cadr vs)] [c (cell-select (cdr cuts) (cddr vs))])
        (cond [(and (equal? a b) (equal? a c)) a]
              [(equal? a b) `(if (< ,k item) ,c ,a)]
              [(equal? b c) `(if (< item ,k) ,a ,b)]
              [(equal? a c) `(if (= item ,k) ,b ,a)]
              [else `(if (< item ,k) ,a (if (= item ,k) ,b ,c))]))))
(define (finite-compile p)
  (define cuts (input-cuts (summary-updates p)))
  (define items (cell-items cuts))
  (define facts (predicate-closure p items))
  (define graph (predicate-graph facts items))
  (define outputs (vector-map car (car graph)))
  (define labels (finite-partition outputs (cdr graph)))
  (define count (+ 1 (apply max (vector->list labels))))
  (define moves (make-vector count))
  (define answers (make-vector count))
  (vector-for-each
    (lambda (answer row label)
      (vector-set! answers label answer)
      (vector-set! moves label (map (lambda (q) (vector-ref labels q)) row)))
    outputs (cdr graph) labels)
  (let ([next (map (lambda (row) (cell-select cuts row)) (vector->list moves))])
    (vector 'finite-summary (vector-ref p 1) '(state)
            (list (state-select next)) (state-select (vector->list answers)) (list (vector-ref labels 0))
            p cuts (car facts) (vector-length labels) moves answers)))
(define (finite-summary p)
  (unless (and (recursive-plan? p) (verified-recursive-updates? p))
    (rec-reject "expected a checked recursive plan" p))
  (let ([result (finite-compile p)])
    (unless (verified-finite-updates? result)
      (rec-reject "failed finite-state simulation check" (summary-updates p)))
    result))
(define (finite-cuts p) (vector-ref p 7))
(define (finite-predicates p) (vector-ref p 8))
(define (finite-reachable-count p) (vector-ref p 9))
(define (finite-moves p) (vector-ref p 10))
(define (finite-answers p) (vector-ref p 11))
(define (finite-state-count p) (vector-length (finite-moves p)))

;; A shortest separating sequence in push order. The empty sequence
;; distinguishes states whose current answers already differ.
(define (finite-witness p a b)
  (define items (cell-items (finite-cuts p)))
  (define seen (make-hashtable equal-hash equal?))
  (define queue '())
  (define (add! x y path)
    (let ([key (cons (min x y) (max x y))])
      (unless (or (= x y) (hashtable-contains? seen key))
        (hashtable-set! seen key #t)
        (set! queue (cons (list x y path) queue)))))
  (add! a b '())
  (let bfs ([front '()])
    (cond [(null? front)
           (and (pair? queue) (let ([f (reverse queue)]) (set! queue '()) (bfs f)))]
          [else
           (let* ([node (car front)] [x (car node)] [y (cadr node)] [path (caddr node)]
                  [answer (finite-answers p)] [edges (finite-moves p)])
             (if (not (eq? (vector-ref answer x) (vector-ref answer y))) (reverse path)
                 (begin
                   (for-each (lambda (u v i) (add! u v (cons i path)))
                             (vector-ref edges x) (vector-ref edges y) items)
                   (bfs (cdr front)))))])))
(define (verified-finite-updates? p)
  ;; Check a simulation from reachable bit tuples into the actual guest
  ;; code. Traverse every edge, starting from the emitted initial state.
  ;; Reconstruct the syntax as well, so a program cannot inspect item
  ;; anywhere except at the identified cuts between input cells.
  (guard (ex [else #f])
    (let* ([raw (vector-ref p 6)]
           [items (cell-items (finite-cuts p))]
           [graph (predicate-graph (predicate-closure raw items) items)]
           [mapping (make-vector (vector-length (car graph)) #f)]
           [n (finite-state-count p)])
      (define (assign! i state)
        (let ([old (vector-ref mapping i)])
          (cond [old (equal? old state)]
                [else (vector-set! mapping i state) #t])))
      (define (check-node i)
        (let* ([s (vector-ref mapping i)] [id (car s)]
               [out (car (vector-ref (car graph) i))])
          (and (equal? (summary-read p s) out)
               (equal? out (vector-ref (finite-answers p) id))
               (for-all
                 (lambda (x dst id*)
                   (let ([next (summary-push p x s)])
                     (and (equal? (list id*) next) (assign! dst next))))
                 items (vector-ref (cdr graph) i) (vector-ref (finite-moves p) id)))))
      (and (recursive-plan? raw) (verified-recursive-updates? raw)
           (equal? (finite-compile raw) p)
           (assign! 0 (summary-empty p))
           (let loop ([i 0])
             (or (= i (vector-length mapping)) (and (check-node i) (loop (+ i 1)))))
           (= n (length (union (map car (vector->list mapping)))))
           (= n (+ 1 (apply max (vector->list (finite-partition (finite-answers p) (finite-moves p))))))))))
