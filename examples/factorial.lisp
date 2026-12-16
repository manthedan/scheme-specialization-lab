((rec factorial (n Num) Num
   (if (< n 2) 1 (* n (factorial (- n 1)))))
 8)
