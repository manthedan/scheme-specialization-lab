;; Two unknown seeds, one known index. Intentionally exponential recursion.
(let ((a (input "a")) (b (input "b")))
  ((rec term (n Num) Num
     (if (< n 2)
         (if (= n 0) a b)
         (+ (term (- n 1)) (term (- n 2)))))
   12))
