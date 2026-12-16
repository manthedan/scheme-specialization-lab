;; A small call-by-value Lisp. Applications are unary, including curried
;; primitives. Core forms are quote, fun, app, if, and prim (lookup by name).
(load "lisp/collections.ss")
(define arities
  (append collection-arities
  '((max . 2) (min . 2) (/ . 2) (prefix? . 2) (string=? . 2) (string-append . 2)
    (list? . 1) (even-list? . 1) (shared? . 1) (cyclic? . 1)
    (+ . 2) (- . 2) (* . 2) (< . 2) (= . 2) (eq? . 2) (cons . 2)
    (car . 1) (cdr . 1) (null? . 1) (pair? . 1) (symbol? . 1) (number? . 1)
    (assq . 2) (fail . 1) (defer . 1) (parse . 1) (same? . 2) (fresh . 1)
    (clock . 1) (read-file . 1) (random . 1) (input . 1) (trace . 1))))

(define (arity name)
  (cond [(assq name arities) => cdr] [else (error 'prim "unknown operation" name)]))
(define (request? name) (memq name '(clock read-file random input trace)))
(define (scalar? v) (or (boolean? v) (real? v) (string? v)))
;; The concrete semantics observes pairs reachable through car and cdr.
;; A back edge is both sharing and a cycle. Other repeated nodes are DAGs.
(define (repeated-pair? root cycle-only?)
  (let ([seen (make-eq-hashtable)])
    (define (walk x)
      (and (pair? x)
           (case (hashtable-ref seen x #f)
             [(visiting) #t]
             [(seen) (not cycle-only?)]
             [else
              (hashtable-set! seen x 'visiting)
              (let ([found (or (walk (car x)) (walk (cdr x)))])
                (hashtable-set! seen x 'seen)
                found)])))
    (walk root)))
(define (perform name args)
  (case name
    [(max) (apply max args)] [(min) (apply min args)]
    [(/) (apply / args)]
    [(string=?) (apply string=? args)]
    [(string-append) (apply string-append args)]
    [(prefix?) (let ([n (string-length (car args))] [s (cadr args)])
                 (and (<= n (string-length s)) (string=? (car args) (substring s 0 n))))]
    [(list?) (list? (car args))]
    [(even-list?) (and (list? (car args)) (even? (length (car args))))]
    [(shared? cyclic?) (repeated-pair? (car args) (eq? name 'cyclic?))]
    [(+) (apply + args)] [(-) (apply - args)] [(*) (apply * args)]
    [(<) (apply < args)] [(=) (apply = args)] [(eq? same?) (apply eq? args)]
    [(cons) (apply cons args)] [(car) (caar args)] [(cdr) (cdar args)]
    [(null?) (null? (car args))] [(symbol?) (symbol? (car args))] [(pair?) (pair? (car args))]
    [(number?) (number? (car args))]
    [(assq) (apply assq args)] [(fail) (error 'guest "bad form" (car args))]
    [(defer) (car args)] [(fresh) (box (car args))]
    [(parse) (let ([n (string->number (car args))])
               (if (real? n) n (error 'parse "expected a real number" (car args))))]
    [else (if (collection-op? name) (collection-perform name args)
              (error 'perform "unknown operation" name))]))

(define (core e)
  (define (call f args) (fold-left (lambda (f a) (list 'app f (core a))) f args))
  (cond
    [(symbol? e) e]
    [(scalar? e) (list 'quote e)]
    [(not (and (list? e) (pair? e))) (error 'core "bad expression" e)]
    [else
     (case (car e)
       [(quote) e]
       [(if) (cons 'if (map core (cdr e)))]
       [(lambda) (list 'fun #f (caadr e) (core (caddr e)))]
       [(rec)
        ;; Preserve the checker's inferred arrow as optional metadata.
        ;; Ordinary evaluation still uses the same three fields of fun.
        (let ([f (list 'fun (cadr e) (car (caddr e)) (core (car (last-pair e))))])
          (if (and (= (length e) 5) (pair? (cadddr e)) (eq? '-> (car (cadddr e))))
              (append f (list (cadddr e))) f))]
       [(let)
        ;; Sequential lets keep the surface syntax convenient for examples.
        (fold-right (lambda (b t) (list 'app (list 'fun #f (car b) t) (core (cadr b))))
                    (core (caddr e)) (cadr e))]
       [(prim) (list 'prim (core (cadr e)))]
       [(static persistent) (core (cadr e))]
       [(dynamic) (core (list 'defer (cadr e)))]
       [else
        (cond
          [(assq (car e) arities)
           (let ([args (if (and (null? (cdr e)) (memq (car e) '(clock empty-hash empty-set empty-ordered))) '(#f) (cdr e))])
             (unless (= (arity (car e)) (length args)) (error 'core "bad arity" e))
             (call (list 'prim (list 'quote (car e))) args))]
          [else (call (core (car e)) (cdr e))])])]))

(define (union . sets)
  (fold-left (lambda (acc k) (if (memq k acc) acc (cons k acc))) '() (apply append sets)))
;; Syntax is immutable. The cache is optional and never part of an image.
(define free-cache (make-weak-eq-hashtable))
(define (free t)
  (or (hashtable-ref free-cache t #f)
      (let ([names (free* t)])
        (hashtable-set! free-cache t names)
        names)))
(define (free* t)
  (cond [(symbol? t) (list t)]
        [(eq? (car t) 'quote) '()]
        [(eq? (car t) 'fun) (remq (cadr t) (remq (caddr t) (free (cadddr t))))]
        [else (apply union (map free (cdr t)))]))
(define (restrict env names)
  (let loop ([xs env] [wanted names])
    (cond [(or (null? xs) (null? wanted)) '()]
          [(memq (caar xs) wanted)
           (cons (car xs) (loop (cdr xs) (remq (caar xs) wanted)))]
          [else (loop (cdr xs) wanted)])))
(define (lookup key env)
  (cond [(assq key env) => cdr] [else (error 'lookup "unbound name" key)]))
