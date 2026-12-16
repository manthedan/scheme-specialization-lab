;; Ordinary Scheme. A configuration is a stack of pending expressions
;; paired with the stars entered since the last character. Text is a
;; list of character codes. No binding-time or control annotations.
(define (recognize cfg text)
  (cond
    [(null? (car cfg)) (null? text)]
    [(eq? (caar cfg) 'empty) (recognize (cons (cdar cfg) (cdr cfg)) text)]
    [(eq? (caar cfg) 'dot)
     (if (null? text) #f
         (recognize (cons (cdar cfg) '()) (cdr text)))]
    [(number? (caar cfg))
     (if (null? text) #f
         (if (= (car text) (caar cfg))
             (recognize (cons (cdar cfg) '()) (cdr text))
             #f))]
    [(eq? (caar (car cfg)) 'cat)
     (recognize (cons (cons (cadar (car cfg)) (cons (caddar (car cfg)) (cdar cfg))) (cdr cfg)) text)]
    [(eq? (caar (car cfg)) 'or)
     (if (recognize (cons (cons (cadar (car cfg)) (cdar cfg)) (cdr cfg)) text)
         #t
         (recognize (cons (cons (caddar (car cfg)) (cdar cfg)) (cdr cfg)) text))]
    ;; Skip a repeated empty iteration. The exit was already tried.
    [(assq (cadar (car cfg)) (cdr cfg)) #f]
    [else
     (if (recognize (cons (cdar cfg) (cdr cfg)) text)
         #t
         (recognize (cons (cons (caddar (car cfg)) (car cfg))
                          (cons (cons (cadar (car cfg)) #t) (cdr cfg))) text))]))
