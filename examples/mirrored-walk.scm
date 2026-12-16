(begin
  (define (walk xs position)
    (if (null? xs)
        position
        (let ((drift (+ position (car xs)))
              (jump (* position position)))
          (+ (walk (cdr xs) (+ drift jump))
             (walk (cdr xs) (- drift jump))))))
  (define (total-position xs) (walk xs 1)))
