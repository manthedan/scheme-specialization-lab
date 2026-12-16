;; Retroactive upgrades for the lab's substring scanners. A checkpoint is
;; taken before the old scanner's first hit. The observation is "has the
;; pattern occurred yet?", with a hit absorbing. Positions are unobserved.
(define (feed-byte machine state byte)
  (if (= state -1) -1
      (vector-ref (vector-ref (vector-ref machine 2) state) byte)))
(define (feed-bytes machine state bytes)
  (fold-left (lambda (s b) (feed-byte machine s b)) state bytes))

;; This is the abstract state of the past. For each old state, retain the
;; exact set of possible tuples of replacement states. Each tuple has one
;; example history. Compute a fixed point, without a bound on input length.
(define-record-type upgrade (fields machines patterns records buckets bits))
(define (plan-upgrade old versions . grammar)
  (define machines (map specialize-search (cons old versions)))
  (define records (if (null? grammar) (map list (iota 256))
                      (map bytes-of (car grammar))))
  (define buckets (make-vector (length (bytes-of old)) '()))
  (define seen (make-hashtable equal-hash equal?))
  (define pending '())
  (define (discover states history)
    (let ([q (car states)])
      (unless (or (= q -1) (hashtable-contains? seen states))
        (hashtable-set! seen states #t)
        (vector-set! buckets q (cons (cons (cdr states) history) (vector-ref buckets q)))
        (set! pending (cons (cons states history) pending)))))
  (when (or (string=? old "") (null? versions) (null? records) (exists null? records))
    (error 'plan-upgrade "need a live old scanner, target(s) and nonempty records"))
  (discover (map (lambda (m) (vector-ref m 0)) machines) '())
  (let bfs ()
    (unless (null? pending)
      (let ([frontier (reverse pending)])
        (set! pending '())
        (for-each
          (lambda (node)
            (for-each
              (lambda (record)
                (discover (map (lambda (m q) (feed-bytes m q record)) machines (car node))
                          (append (cdr node) record)))
              records))
          frontier))
      (bfs)))
  (let* ([classes (vector-map (lambda (xs) (list->vector (reverse xs))) buckets)]
         [largest (apply max (map vector-length (vector->list classes)))])
    (make-upgrade machines (map bytes-of versions) records classes (bitwise-length (- largest 1)))))

;; A tag is a local index within the bucket of the retained old state.
;; This table and the update code are shared across all checkpoints.
(define (upgrade-entry plan)
  (cons (vector-ref (car (upgrade-machines plan)) 0) 0))
(define (decode-tag plan saved)
  (car (vector-ref (vector-ref (upgrade-buckets plan) (car saved)) (cdr saved))))
(define (update-tag plan saved record)
  (unless (member record (upgrade-records plan)) (error 'update-tag "invalid record" record))
  (let* ([states (cons (car saved) (decode-tag plan saved))]
         [next (map (lambda (m s) (feed-bytes m s record)) (upgrade-machines plan) states)]
         [q (car next)])
    (and (not (= q -1))
         (let ([bucket (vector-ref (upgrade-buckets plan) q)])
           (let find ([i 0])
             (if (equal? (car (vector-ref bucket i)) (cdr next))
                 (cons q i) (find (+ i 1))))))))

;; Existing untagged saves can sometimes still be upgraded. Track all
;; hypotheses in parallel. Stop at the first disagreement in observable
;; output, even if the states would converge at some later point.
(define (possibilities plan q target)
  (let ([bucket (vector-ref (upgrade-buckets plan) q)])
    (when (zero? (vector-length bucket)) (error 'possibilities "unreachable checkpoint" q))
    (fold-left (lambda (xs item)
                 (let ([s (list-ref (car item) target)])
                   (if (memv s xs) xs (cons s xs))))
               '() (vector->list bucket))))
(define (recover plan q target bytes)
  (let ([machine (list-ref (cdr (upgrade-machines plan)) target)])
    (let loop ([states (possibilities plan q target)] [tail bytes] [n 0])
      (cond [(null? (cdr states)) (list 'ready (car states) n)]
            [(memv -1 states) (list 'conflict n)]
            [(null? tail) (list 'waiting (list-sort < states) n)]
            [else
             (let ([next (map (lambda (s) (feed-byte machine s (car tail))) states)])
               (loop (union next) (cdr tail) (+ n 1)))]))))

;; Two old histories and a shortest continuation that separates this
;; pair. Finish the longer matched prefix. The shorter one cannot possibly
;; finish in that many bytes. An already accepted state needs no suffix.
(define (upgrade-witness plan q target)
  (define m (list-ref (cdr (upgrade-machines plan)) target))
  (define prefixes (vector-ref m 1))
  (define (state item) (list-ref (car item) target))
  (define bucket (vector->list (vector-ref (upgrade-buckets plan) q)))
  (when (null? bucket) (error 'upgrade-witness "unreachable checkpoint" q))
  (let* ([a (car bucket)]
         [b (find (lambda (v) (not (= (state a) (state v)))) (cdr bucket))])
    (and b
         (let ([x (state a)] [y (state b)])
           (list (cdr a) (cdr b)
                 (if (or (= x -1) (= y -1)) '()
                     (list-tail (list-ref (upgrade-patterns plan) target)
                                (max (length (vector-ref prefixes x))
                                     (length (vector-ref prefixes y))))))))))

;; The first disputed hit either predates this checkpoint or crosses it.
;; In the latter case its last n bytes are known. Ask the keeper of the
;; past about exactly the missing suffix. No history is read here.
(define (ask-past plan q target future)
  (let ([result (recover plan q target future)])
    (and (eq? (car result) 'conflict)
         (let ([pattern (list-ref (upgrade-patterns plan) target)] [n (cadr result)])
           (if (zero? n)
               (list 'contained? pattern)
               (list 'ended-with? (list-head pattern (- (length pattern) n))))))))
