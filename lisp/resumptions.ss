;; Generic interface for staged list interpreters. A 'walk' changes
;; static configuration on the same list. An 'again' restarts the
;; interpreter with a shorter list and a new, statically known value.
(define (resumable-program body)
  `(rec again (x) (rec walk (s) ,(unstage body))))

;; The existing self-generated compiler generator specializes one entry
;; at a time. Use the guest machine to bound work, including static walks.
(define (resumption-compiler body)
  (let ([compiler (generate body)])
    (unless (equal? compiler (mix mix-source body))
      (error 'resumption-compiler "generator disagrees with direct specialization"))
    (core (unary-program compiler))))

(define-record-type resumptions (fields source entries steps))
(define (specialize-resumptions compiler initial)
  (define ids (make-hashtable equal-hash equal?))
  (define entries (make-vector 63))
  (define steps 0)
  (define (intern! value)
    (or (hashtable-ref ids value #f)
        (let ([i (hashtable-size ids)])
          ;; The recursive analyzer also reserves one key for the wrapper.
          (when (= i (vector-length entries)) (rec-reject "too many static resumptions" i))
          (hashtable-set! ids value i)
          (vector-set! entries i value)
          i)))
  (define (specialize value)
    (let loop ([s (start-core (list 'app compiler (list 'quote value)) '())])
      (cond [(eq? 'done (car s)) (cadr s)]
            [(eq? 'need (car s)) (rec-reject "effect during specialization" (cadr s))]
            [(>= steps 2000000) (rec-reject "static walk budget exhausted" steps)]
            [else (set! steps (+ 1 steps)) (loop (step s))])))
  ;; The only operation with special treatment is a call crossing a
  ;; staging boundary. Do not merge alternatives or cache their answers.
  (define (link e)
    (cond [(not (pair? e)) e]
          [(eq? (car e) 'again)
           (unless (and (= (length e) 3) (equal? (cadr e) '(cdr x))
                        (pair? (caddr e)) (eq? (caaddr e) 'quote))
             (rec-reject "expected a static target and one tail" e))
           (list 'again '(cdr x) (intern! (cadr (caddr e))))]
          [(eq? (car e) 'quote)
           (unless (or (boolean? (cadr e)) (exact-real? (cadr e)))
             (rec-reject "expected a scalar literal" e))
           (cadr e)]
          [else (cons (car e) (map link (cdr e)))]))
  (define (dispatch rev)
    (fold-left (lambda (rest row) (list 'if (list '= 'pc (car row)) (cdr row) rest))
               (cdar rev) (cdr rev)))
  (intern! initial)
  (let loop ([i 0] [rev '()])
    (if (= i (hashtable-size ids))
        (make-resumptions
          `(begin
             (define (again x pc) ,(dispatch rev))
             (define (query x) (again x 0)))
          (list-head (vector->list entries) i) steps)
        (let ([body (link (specialize (vector-ref entries i)))])
          (loop (+ 1 i) (cons (cons i body) rev))))))
