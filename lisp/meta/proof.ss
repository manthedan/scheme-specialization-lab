(define meta-infer (read-one "lisp/meta/infer.scm"))
(define-record-type loop-proof (fields source width rows work))
(define (meta-demand ok e)
  (unless ok (rec-reject "unsupported fixed-point residual" e)))
(define (meta-form? e tag n)
  (and (list? e) (= (length e) n) (eq? (car e) tag)))

;; Check the stop condition and tail call, independently of variable
;; names. Return the parameter, straight-line bindings and joined value.
(define (loop-parts program n)
  (guard (ex [(discovery-miss? ex) (raise ex)]
             [else (rec-reject "outside the supported loop grammar" 'residual)])
    (parse-loop program n)))
(define (parse-loop program n)
  (meta-demand (and (fixnum? n) (<= 1 n 65536)
                    (meta-form? program 'let 3) (= 1 (length (cadr program)))
                    (= 2 (length (caadr program))) (binder? (caddr program))
                    (eq? (caar (cadr program)) (caddr program))) program)
  (let* ([call (cadar (cadr program))] [fn (car call)] [name (cadr fn)]
         [arg (car (caddr fn))] [body (cadddr fn)] [bs (cadr body)]
         [last (car (last-pair bs))] [stop (cadr last)] [more (cadadr stop)]
         [code (list-head bs (- (length bs) 1))] [tail (cadddr stop)]
         [seen (make-eq-hashtable)])
    (meta-demand (and (equal? (cdr call) '(x)) (meta-form? fn 'rec 4)
                      (equal? (caddr fn) (list arg)) (meta-form? body 'let 3)
                      (eq? (car last) (caddr body))
                      (meta-form? stop 'if 4) (equal? (cadr stop) (list '= more arg))
                      (eq? arg (caddr stop)) (meta-form? tail 'let 3)
                      (equal? (cadr tail) (list (list (caddr tail) (list name more))))
                      (for-all binder? (list arg name more (caddr tail) (car last)))
                      (= 5 (length (union (list arg name more (caddr tail) (car last)))))) stop)
    (meta-demand (= 2 (length last)) last)
    (for-each (lambda (v) (hashtable-set! seen v 'reserved)) (list name (car last) (caddr tail)))
    (hashtable-set! seen arg 'set)
    (for-each
      (lambda (b)
        (let ([v (car b)] [e (cadr b)])
          (meta-demand
            (and (= (length b) 2) (binder? v) (not (hashtable-contains? seen v))
                 (or (and (meta-form? e 'bit-member? 3) (eq? (cadr e) arg)
                          (fixnum? (caddr e)) (<= 0 (caddr e)) (< (caddr e) n))
                     (and (meta-form? e 'if 4) (eq? 'test (hashtable-ref seen (cadr e) #f))
                          (in-mask? (caddr e) n) (equal? (cadddr e) 0))
                     (and (meta-form? e 'bits-or 3)
                          (for-all (lambda (x)
                                     (or (eq? 'set (hashtable-ref seen x #f)) (equal? x 0)))
                                   (cdr e))))) b)
          (hashtable-set! seen v (if (eq? (car e) 'bit-member?) 'test 'set))))
      code)
    (meta-demand (eq? 'set (hashtable-ref seen more #f)) more)
    (list arg code more)))

;; Check the proposed relation independently. Walk the straight-line
;; expression backwards from the answer. Union distributes over bit
;; contributions. A direct use of the input proves inflationarity.
(define (check-loop-proof p)
  (guard (e [else #f])
    (let* ([n (loop-proof-width p)] [parts (loop-parts (loop-proof-source p) n)]
           [arg (car parts)] [wanted (make-eq-hashtable)] [tests (make-eq-hashtable)]
           [table (make-vector n 0)] [rows (loop-proof-rows p)])
      (define (need! v) (unless (equal? v 0) (hashtable-set! wanted v #t)))
      (define (consume! v) (hashtable-delete! wanted v))
      (need! (caddr parts))
      (for-each
        (lambda (b)
          (let ([v (car b)] [e (cadr b)])
            (case (car e)
              [(bits-or)
               (when (hashtable-contains? wanted v)
                 (consume! v) (for-each need! (cdr e)))]
              [(if)
               (when (hashtable-contains? wanted v)
                 (consume! v)
                 (hashtable-set! tests (cadr e)
                   (bitwise-ior (caddr e) (hashtable-ref tests (cadr e) 0))))]
              [(bit-member?)
               (let ([i (caddr e)])
                 (vector-set! table i (bitwise-ior (vector-ref table i) (hashtable-ref tests v 0)))
                 (hashtable-delete! tests v))])))
        (reverse (cadr parts)))
      (and (= 1 (hashtable-size wanted)) (hashtable-contains? wanted arg)
           (zero? (hashtable-size tests)) (equal? rows (vector->list table))))))

(define (infer-loop program n . limit)
  (define table (make-vector n 0))
  (define visited (make-eq-hashtable))
  (define (add! tree)
    (unless (or (null? tree) (hashtable-contains? visited tree))
      (hashtable-set! visited tree #t)
      (if (integer? (car tree))
          (let ([i (car tree)])
            (vector-set! table i (bitwise-ior (vector-ref table i) (cdr tree))))
          (begin (add! (car tree)) (add! (cdr tree))))))
  (let* ([parts (loop-parts program n)]
         [result (bounded-run (apply guest-call meta-infer parts)
                              (if (null? limit) (greatest-fixnum) (car limit)))]
         [v (attempt-value result)])
    (and (eq? 'done (attempt-status result))
         (begin
           (meta-demand (and (pair? v) (eq? (car v) #t)) 'not-inflationary)
           (add! (cdr v))
           (let ([p (make-loop-proof program n (vector->list table) (attempt-work result))])
             (meta-demand (check-loop-proof p) 'unverified)
             p)))))
