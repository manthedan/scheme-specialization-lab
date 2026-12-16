;; A domain-specific finite-state specializer. At the input frontier the
;; guest tells us exactly what it would still need if more text arrived.
(define matcher (core (read-one "examples/search.lisp")))
(define (bytes-of s) (bytevector->u8-list (string->utf8 s)))
(define (match-term pattern text)
  `(app (app ,matcher (quote ,pattern)) (quote ,text)))
(define (naive-search pattern text)
  (eq? #t (guest-result (start-core (match-term (bytes-of pattern) (bytes-of text)) '()))))

;; Enumerate reachable suffixes. Intern a state before computing its
;; successors so back edges become table entries, not infinite expansion.
;; The pattern can only distinguish its own bytes and "anything else".
(define (specialize-search pattern)
  (define p (bytes-of pattern))
  (define alphabet (union p))
  (define m (length p))
  (define states (make-vector m))
  (define rows (make-vector m))
  (define seen (make-hashtable equal-hash equal?))
  (define count 0)
  (define (intern suffix)
    (cond [(eq? suffix #t) -1]
          [(hashtable-ref seen suffix #f) => values]
          [else
           (let ([id count])
             (unless (and (< id m) (< (length suffix) m)
                          (equal? suffix (list-head p (length suffix))))
               (error 'specialize-search "expected a proper pattern prefix" suffix))
             (set! count (+ id 1))
             (vector-set! states id suffix)
             (hashtable-set! seen suffix id)
             id)]))
  (define (transition prefix byte)
    ;; All inputs to this single step are now known. Run the original
    ;; matcher at specialization time, then decode its constant result.
    (let ([code (collapse (match-term p (append prefix (list byte))))])
      (intern (guest-result (start code)))))
  (define entry (if (zero? m) -1 (intern '())))
  (let loop ([i 0])
    (when (< i count)
      (let* ([prefix (vector-ref states i)]
             [row (make-vector 256 (transition prefix 256))])
        (for-each (lambda (byte) (vector-set! row byte (transition prefix byte))) alphabet)
        (vector-set! rows i row)
        (loop (+ i 1)))))
  (vector entry states rows))

;; The generated scanner contains only data and a tail loop. It can run
;; in fresh Chez with no interpreter, specializer or pattern in scope.
(define (scanner-source machine . count?)
  (define (finish result)
    (if (and (pair? count?) (car count?)) `(cons ,result i) result))
  `(lambda (text)
     (let ([input (string->utf8 text)] [rows (quote ,(vector-ref machine 2))])
       (let loop ([state ,(vector-ref machine 0)] [i 0])
         (cond [(= state -1) ,(finish #t)]
               [(= i (bytevector-length input)) ,(finish #f)]
               [else
                (loop (vector-ref (vector-ref rows state) (bytevector-u8-ref input i))
                      (+ i 1))])))))
(define (compile-search pattern) (eval (scanner-source (specialize-search pattern))))
(define (measured-scanner machine) (eval (scanner-source machine #t)))
