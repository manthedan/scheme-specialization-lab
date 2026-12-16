;; Naive substring search on lists of UTF-8 bytes. Restart one byte later
;; on a mismatch. If the chunk runs out, return the still viable suffix.
;; Only #t means a complete match. No failure table or skip distances.
(lambda (pattern)
  (lambda (text)
    ((rec try (start)
       ((rec compare (cursors)
          (let ((p (car cursors))
                (s (cdr cursors)))
            (if (null? p) #t
                (if (null? s) start
                    (if (= (car p) (car s))
                        (compare (cons (cdr p) (cdr s)))
                        (try (cdr start)))))))
        (cons pattern start)))
     text)))
