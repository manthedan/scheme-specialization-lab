;; Immutable guest data. A radix node has sixteen links. Only the
;; modified path is copied. Everything in a checkpoint is ordinary data.
(define on-collection-work (make-parameter #f))
(define (collection-work! n) (when (on-collection-work) ((on-collection-work) n)))
(load "lisp/structural/avl.ss")
(define (guest-kind? v tag)
  (and (vector? v) (positive? (vector-length v)) (eq? (vector-ref v 0) tag)))
(define (guest-collection? v)
  (or (guest-kind? v 'array) (guest-kind? v 'hash) (guest-kind? v 'set) (guest-kind? v 'ordered)))
(define (trie-digit i shift) (bitwise-and 15 (bitwise-arithmetic-shift-right i shift)))
(define (trie-read tree shift i)
  (collection-work! 1)
  (cond [(not tree) #f] [(negative? shift) tree]
        [else (trie-read (vector-ref tree (trie-digit i shift)) (- shift 4) i)]))
(define (trie-write tree shift i v)
  (if (negative? shift) v
      (let* ([copy (if tree (vector-copy tree) (make-vector 16 #f))]
             [j (trie-digit i shift)])
        (collection-work! 16)
        (vector-set! copy j (trie-write (vector-ref copy j) (- shift 4) i v))
        copy)))
(define (array-shift n) (* 4 (quotient (max 0 (- (bitwise-length (max 0 (- n 1))) 1)) 4)))
(define (guest-array n fill)
  (unless (and (fixnum? n) (>= n 0)) (error 'make-array "bad length" n))
  (vector 'array n fill #f))
(define (guest-array-op op a i val)
  (unless (guest-kind? a 'array) (error op "expected array" a))
  (let* ([n (vector-ref a 1)] [fill (vector-ref a 2)] [tree (vector-ref a 3)]
         [shift (array-shift n)])
    (case op
      [(array-length) n]
      [(array-push)
       (unless (fixnum? (+ n 1)) (error op "array too large"))
       (let* ([new-shift (array-shift (+ n 1))]
              [root (if (= shift new-shift) tree
                        (let ([r (make-vector 16 #f)]) (vector-set! r 0 tree) r))])
         (vector 'array (+ n 1) fill (trie-write root new-shift n (vector i))))]
      [(array->list)
       (let loop ([k (- n 1)] [out '()])
         (if (< k 0) out (loop (- k 1) (cons (guest-array-op 'array-ref a k #f) out))))]
      [else
       (unless (and (fixnum? i) (<= 0 i) (< i n)) (error op "index out of range" i n))
       (if (eq? op 'array-ref)
           (let ([box (trie-read tree shift i)]) (if box (vector-ref box 0) fill))
           (vector 'array n fill (trie-write tree shift i (vector val))))])))
;; Stable across processes. Bucket equality resolves full 32-bit collisions.
(define (guest-key? k)
  (or (and (rational? k) (exact? k)) (string? k) (boolean? k)
      (and (symbol? k) (not (gensym? k)))))
(define (guest-hash k)
  (unless (guest-key? k) (error 'hash "expected an exact rational, string, boolean or interned symbol" k))
  (cond [(integer? k) (bitwise-and k #xffffffff)]
        [(rational? k) (bitwise-and (+ (numerator k) (* 31 (denominator k))) #xffffffff)]
        [(boolean? k) (if k 1 0)]
        [else
         (let ([s (if (symbol? k) (symbol->string k) k)])
           (collection-work! (string-length s))
           (string-fold-hash s))]))
(define (string-fold-hash s)
  (let loop ([i 0] [h 2166136261])
    (if (= i (string-length s)) h
        (loop (+ i 1)
              (bitwise-and #xffffffff (* 16777619 (bitwise-xor h (char->integer (string-ref s i)))))))))
(define (guest-map-op kind op table key value)
  (unless (guest-kind? table kind) (error op "wrong collection kind" kind))
  (let ([n (vector-ref table 1)] [tree (vector-ref table 2)])
    (if (memq op '(hash-size set-size)) n
        (let* ([h (guest-hash key)] [bucket (or (trie-read tree 28 h) '())]
               [old (find (lambda (kv) (collection-work! 1) (equal? key (car kv))) bucket)])
          (case op
            [(hash-get) (if old (cdr old) value)]
            [(hash-has? set-has?) (and old #t)]
            [else
             (let* ([drop? (memq op '(hash-remove set-remove))]
                    [others (if old (remq old bucket) bucket)]
                    [next (if drop? others (cons (cons key (if (eq? kind 'set) #t value)) others))])
               (when old (collection-work! (length bucket)))
               (vector kind (+ n (if old -1 0) (if drop? 0 1))
                       (trie-write tree 28 h (and (pair? next) next))))])))))
(define collection-arities
  '((empty-ordered . 1) (ordered-add . 3) (ordered-raise . 3)
    (sum-below . 2) (sum-above . 2) (peak-below . 2) (peak-above . 2)
    (bits-and . 2) (bits-count . 1) (bits-first . 1)
    (bits-or . 2) (bits-move . 3) (bit-member? . 2) (whole? . 1)
    (make-array . 2) (array? . 1) (array-length . 1) (array-ref . 2) (array-set . 3)
    (array-push . 2) (list->array . 1) (array->list . 1)
    (empty-hash . 1) (hash? . 1) (hash-size . 1) (hash-get . 3) (hash-has? . 2)
    (hash-put . 3) (hash-remove . 2) (empty-set . 1) (set? . 1)
    (set-size . 1) (set-add . 2) (set-remove . 2) (set-has? . 2)))
(define (collection-op? op) (assq op collection-arities))
(define (collection-perform op args)
  (let ([a (car args)] [b (and (pair? (cdr args)) (cadr args))]
        [c (and (pair? (cdr args)) (pair? (cddr args)) (caddr args))])
    (case op
      [(empty-ordered) (vector 'ordered #f)]
      [(ordered-add ordered-raise sum-below sum-above peak-below peak-above)
       (ordered-operation op a b c)]
      [(whole?) (and (integer? a) (exact? a))]
      [(bits-count bits-first) (bit-operation op a 0 #f)]
      [(bits-and bits-or bits-move bit-member?) (bit-operation op a b c)]
      [(make-array) (guest-array a b)]
      [(array?) (guest-kind? a 'array)] [(hash?) (guest-kind? a 'hash)] [(set?) (guest-kind? a 'set)]
      [(list->array)
       (unless (list? a) (error op "expected a proper list"))
       (fold-left (lambda (v x) (guest-array-op 'array-push v x #f)) (guest-array 0 #f) a)]
      [(array-ref array-set array-length array-push array->list) (guest-array-op op a b c)]
      [(empty-hash) (vector 'hash 0 #f)] [(empty-set) (vector 'set 0 #f)]
      [(hash-size hash-remove hash-has? hash-get hash-put) (guest-map-op 'hash op a b c)]
      [else (guest-map-op 'set op a b c)])))

;; Nonnegative integer bitmaps. Truncation is part of the shift, so a
;; huge item cannot force allocation proportional to its numeric value.
(define (bit-operation op bits n bound)
  (define (nat? x) (and (integer? x) (exact? x) (>= x 0)))
  (define (words b) (+ 1 (quotient b 64)))
  (unless (and (nat? bits) (nat? n)) (error op "expected natural numbers" bits n))
  (case op
    [(bits-count bits-first)
     (collection-work! (words (bitwise-length bits)))
     (if (eq? op 'bits-count) (bitwise-bit-count bits) (bitwise-first-bit-set bits))]
    [(bits-or bits-and)
     (collection-work! (words (max (bitwise-length bits) (bitwise-length n))))
     ((if (eq? op 'bits-or) bitwise-ior bitwise-and) bits n)]
    [(bit-member?) (collection-work! 1) (and (< n (bitwise-length bits)) (bitwise-bit-set? bits n))]
    [else
     (unless (and (nat? bound) (<= bound 65535)) (error op "bad bitmap limit" bound))
     (collection-work! (words bound))
     (if (> n bound) 0
         (bitwise-bit-field (bitwise-arithmetic-shift-left bits n) 0 (+ 1 bound)))]))
