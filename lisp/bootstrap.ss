;; Elaborate the original lab's surface forms into this Lisp. There is
;; no host eval here. The machine sees the same recursive lambda terms
;; that it sees for any other program, with ordinary data as arguments.
(define (unstage e)
  (define (clauses rows)
    (cond [(null? rows) (error 'unstage "missing else" e)]
          [(eq? (caar rows) 'else) (unstage (cadar rows))]
          [else (list 'if (unstage (caar rows)) (unstage (cadar rows))
                      (clauses (cdr rows)))]))
  (cond [(not (pair? e)) e]
        [(eq? (car e) 'quote) e]
        [(eq? (car e) 'cond) (clauses (cdr e))]
        [(eq? (car e) 'later) (unstage (cdr e))]
        [(eq? (car e) 'lift) (unstage (cadr e))]
        [(eq? (car e) 'list)
         (fold-right (lambda (a b) (list 'cons (unstage a) b)) ''() (cdr e))]
        [(memq (car e) '(caar cadr cdar cddr caadr cadar caddr cadadr caddar))
         (let ([letters (symbol->string (car e))])
           (fold-right (lambda (letter x) (list (if (char=? letter #\a) 'car 'cdr) x))
                       (unstage (cadr e))
                       (string->list (substring letters 1 (- (string-length letters) 1)))))]
        [(eq? (car e) 'error) (list 'fail (unstage (cadddr e)))]
        [else (map unstage e)]))

(define (binary-program body)
  `(lambda (s)
     (rec loop (x)
       ((rec walk (s) ,(unstage body)) s))))
(define (unary-program body)
  `(rec loop (x) ,(unstage body)))
(define (guest-call f . args)
  (start (fold-left (lambda (f a) (list f (list 'quote a))) f args)))
(define (guest-result s)
  (let ([end (advance s)])
    (unless (eq? 'done (car end)) (error 'guest-result "unexpected effect"))
    (cadr end)))
