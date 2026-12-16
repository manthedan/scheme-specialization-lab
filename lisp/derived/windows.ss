(load "lisp/derived/addresses.ss")
(load "lisp/derived/window-source.ss")
(load "lisp/derived/window-code.ss")

(define (win-analysis defs)
  (let ([spec (window-spec defs)])
    (if (eq? (car spec) 'rolling)
        (list (list 'source spec) '(schedule inverse))
        (let* ([range? (eq? (car spec) 'range)]
               [facts (if range? (addr-solve (caddr spec) '(< z arg))
                          (addr-solve #f (cadddr spec)))]
               [layouts (win-field facts 'layouts)]
               [small? (and range? (number? (cadr spec)) (<= (cadr spec) 4))])
          (derive-require (pair? layouts) "no legal point update")
          (cons (list 'source spec)
                (cons (list 'schedule (if small? 'registers 'indexed)) facts))))))
(define (derive-windows defs)
  (let* ([facts (win-analysis defs)] [spec (win-field facts 'source)])
    (case (win-field facts 'schedule)
      [(inverse) (derived-plan 'rolling-fold defs facts (win-rolling (cadr spec)))]
      [(registers) (derived-plan 'window-registers defs facts (win-registers (cadr spec) (caddr spec)))]
      [else (derived-plan 'ordered-region defs facts
                          (window-memory-code spec facts (car (win-field facts 'layouts))))])))
