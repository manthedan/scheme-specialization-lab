;; The forecast file is a number stored as text. Capture the forecast
;; and the time, then wait for a reading. Only the night branch rolls.
(let ((scale (static (+ 1 2)))
      (hour (clock))
      (forecast (parse (read-file "forecast")))
      (score (persistent
               (lambda (reading Num)
                 (+ (* reading reading) (* scale reading)))))
      (reading (input "reading")))
  (+ (score reading)
     (+ forecast (if (< hour 12) 0 (random 6)))))
