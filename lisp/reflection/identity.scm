;; A guest-to-guest optimizer over well-formed core terms. The arguments
;; of app are normalized before testing for an anonymous identity. Never
;; descend into quoted data or optional function annotations.
(rec clean (t)
  (if (symbol? t) t
      (let ((tag (car t)) (a (car (cdr t))))
        (if (eq? tag 'quote) t
            (if (eq? tag 'prim) (cons tag (cons (clean a) '()))
                (let ((b (car (cdr (cdr t)))))
                  (if (eq? tag 'app)
                      (let ((f (clean a)) (arg (clean b)))
                        (if (if (pair? f)
                                (if (eq? (car f) 'fun)
                                    (if (car (cdr f)) #f
                                        (eq? (car (cdr (cdr f))) (car (cdr (cdr (cdr f))))))
                                    #f)
                                #f)
                            arg
                            (cons tag (cons f (cons arg '())))))
                      (let ((tail (cdr (cdr (cdr t)))))
                        (if (eq? tag 'if)
                            (cons tag (cons (clean a) (cons (clean b) (cons (clean (car tail)) '()))))
                            (cons tag (cons a (cons b (cons (clean (car tail)) (cdr tail))))))))))))))
