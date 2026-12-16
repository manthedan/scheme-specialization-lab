;; Export only the verified fast path. The usual guest entry retains
;; the original program for values outside these arithmetic contracts.
(define (branch-scheme p name)
  (define (native t)
    (cond [(not (pair? t)) t]
          [(eq? 'quote (car t)) t]
          [(eq? 'let (car t))
           `(let* ,(map (lambda (b) (list (car b) (native (cadr b)))) (cadr t))
              ,(native (caddr t)))]
          [(eq? 'rec (car t))
           `(letrec ((,(cadr t) (lambda ,(caddr t) ,(native (cadddr t))))) ,(cadr t))]
          [(eq? 'bits-or (car t)) (cons 'bitwise-ior (map native (cdr t)))]
          [(eq? 'bit-member? (car t)) (cons 'bitwise-bit-set? (map native (cdr t)))]
          [else (map native t)]))
  (unless (and (binder? name) (verified-branches? p))
    (error 'branch-scheme "expected a checked plan and a function name"))
  (let ([signed? (moments? (branch-proof p))])
    `(define (,name xs)
       (let ((push ,(native (branch-step p))) (readout ,(native (branch-read p))))
         (let loop ((rest xs) (state ',(branch-initial p)))
           (if (null? rest) (readout state)
               (let ((item (car rest)))
                 (unless (and (integer? item) (exact? item) ,@(if signed? '() '((>= item 0))))
                   (error ',name ,(if signed? "expected an exact integer" "expected a nonnegative exact integer") item))
                 (loop (cdr rest) ((push item) state)))))))))
