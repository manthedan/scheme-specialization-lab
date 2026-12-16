;; A small syntax for expression trees. No guest forms come from text.
;; Keep every occurrence of a star distinct, including copies made by +.
(define (regex-tree pattern mode)
  (define n (string-length pattern))
  (define i 0)
  (define serial 0)
  (define (bad reason) (error 'regex-tree reason pattern i))
  (define (peek) (and (< i n) (string-ref pattern i)))
  (define (next!) (let ([c (peek)]) (set! i (+ i 1)) c))
  (define (atom)
    (let ([c (next!)])
      (case c
        [(#\() (let ([inner (choice)])
                 (unless (eqv? (peek) #\)) (bad "missing closing parenthesis"))
                 (next!) inner)]
        [(#\\) (unless (peek) (bad "trailing escape"))
               (when (char-alphabetic? (peek)) (bad "use literal characters or escaped punctuation"))
               (when (char-numeric? (peek)) (bad "backreferences are unsupported"))
               (char->integer (next!))]
        [(#\.) 'dot]
        [(#\* #\? #\+) (bad "unexpected quantifier")]
        [(#\[ #\] #\{ #\} #\^ #\$) (bad "unsupported metacharacter")]
        [else (char->integer c)])))
  (define (piece)
    (let ([a (atom)])
      (case (peek)
        [(#\*) (next!) (list 'star a)]
        [(#\+) (next!) (list 'cat a (list 'star a))]
        [(#\?) (next!) (list 'or 'empty a)]
        [else a])))
  (define (sequence)
    (let loop ([rev '()])
      (if (memv (peek) '(#f #\| #\)))
          (if (null? rev) 'empty
              (fold-left (lambda (r l) (list 'cat l r)) (car rev) (cdr rev)))
          (loop (cons (piece) rev)))))
  (define (choice)
    (let loop ([left (sequence)])
      (if (eqv? (peek) #\|)
          (begin (next!) (loop (list 'or left (sequence)))) left)))
  (define (tag e)
    (set! serial (+ serial 1))
    (when (> serial 512) (bad "expanded pattern exceeds syntax budget"))
    (cond [(not (pair? e)) e]
          [(eq? (car e) 'star)
           (let ([id (string->symbol (format "star~a" serial))])
             (list 'star id (tag (cadr e))))]
          [else (let ([left (tag (cadr e))]) (list (car e) left (tag (caddr e))))]))
  (when (> n 512) (bad "pattern exceeds syntax budget"))
  (let ([tree (choice)])
    (when (peek) (bad "unexpected closing parenthesis"))
    (case mode
      [(full) (tag tree)]
      [(search) (tag (list 'cat '(star dot) (list 'cat tree '(star dot))))]
      [else (bad "expected full or search")])))

(define (regex-input text) (map char->integer (string->list text)))
(define (regex-start tree) (list (list tree)))
