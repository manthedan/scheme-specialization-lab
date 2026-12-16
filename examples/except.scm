;; How much was spent outside the requested category?
(define (outside rows category)
  (if (null? rows) 0
      (let ((entry (car rows))
            (rest (outside (cdr rows) category)))
        (if (= (car entry) category) rest (+ (cdr entry) rest)))))
