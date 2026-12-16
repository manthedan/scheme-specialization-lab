(load "experiments.ss")

;; The profiler counts calls to step, separately from completed primitives.
(assert (equal? (measure (start '(+ 2 3)) #f '+) '(5 12 1)))
(printf "Result, CEK transitions, additions   ~s~%" (measure (start '(+ 2 3)) #f '+))

(define p (plan-upgrade "ab" '("aab")))
(define (tagged plan text)
  (fold-left (lambda (state byte) (and state (update-tag plan state (list byte))))
             (upgrade-entry plan) (bytes-of text)))
(define left (tagged p "ba"))
(define right (tagged p "aa"))
(assert (= (car left) (car right) 1))
(assert (not (= (cdr left) (cdr right))))
(printf "Saved (old-state . tag) for ba and aa   ~s and ~s~%" left right)
(define (report future)
  (printf "Untagged, next bytes ~s   ~s~%" future (recover p 1 0 (bytes-of future))))
(for-each report '("" "a" "b"))
(assert (equal? '(waiting (1 2) 0) (recover p 1 0 '())))
(assert (equal? '(ready 2 1) (recover p 1 0 (bytes-of "a"))))
(assert (equal? '(conflict 1) (recover p 1 0 (bytes-of "baab"))))
(assert (equal? '(ready 0 1) (recover p 1 0 (bytes-of "c"))))
(assert (= 1 (upgrade-bits p)))
(define question (ask-past p 1 0 (bytes-of "b")))
(assert (equal? question (list 'ended-with? (bytes-of "aa"))))
(assert (not (ask-past p 1 0 (bytes-of "a"))))
(printf "Question on conflict   ~s~%"
        (list (car question) (utf8->string (u8-list->bytevector (cadr question)))))
(define paired (plan-upgrade "ab" '("aab") '("aa" "bb")))
(assert (= 0 (upgrade-bits paired)))
(assert (equal? '(ready 2 0) (recover paired 1 0 '())))
(printf "Extra bits, unrestricted / complete aa-or-bb records   ~a / ~a~%"
        (upgrade-bits p) (upgrade-bits paired))

(define menu (map (lambda (n) (string-append (make-string (+ n 2) #\a) "b")) (iota 15)))
(define many (plan-upgrade "ab" menu))
(assert (= 4 (upgrade-bits many)))
(assert (= 16 (vector-length (vector-ref (upgrade-buckets many) 1))))
(printf "15 possible upgrades, 16 distinct futures, ~a extra bits~%" (upgrade-bits many))

;; Check every reachable bucket, every outgoing byte and each generated
;; counterexample. Stored histories are used only to verify the construction.
(define (verify plan)
  (define ms (upgrade-machines plan))
  (define (scan history)
    (map (lambda (m) (feed-bytes m (vector-ref m 0) history)) ms))
  (define (hit? input t) (= -1 (list-ref (cdr (scan input)) t)))
  (define (check-bucket q)
    (let ([entries (vector-ref (upgrade-buckets plan) q)])
      (unless (zero? (vector-length entries))
        (do ([t 0 (+ t 1)]) ((= t (length (cdr ms))))
          (let ([proof (upgrade-witness plan q t)])
            (if proof
                (let ([a (car proof)] [b (cadr proof)] [suffix (caddr proof)])
                  (assert (= q (car (scan a)) (car (scan b))))
                  (assert (not (eq? (hit? (append a suffix) t)
                                    (hit? (append b suffix) t))))
                  ;; The generated question must give the right answer
                  ;; for every history representative in the bucket.
                  (let* ([query (ask-past plan q t suffix)]
                         [fragment (cadr query)]
                         [n (cadr (recover plan q t suffix))])
                    (do ([i 0 (+ i 1)]) ((= i (vector-length entries)))
                      (let* ([past (cdr (vector-ref entries i))]
                             [k (- (length past) (length fragment))]
                             [answer (case (car query)
                                       [(contained?) (hit? past t)]
                                       [(ended-with?) (and (>= k 0) (equal? (list-tail past k) fragment))])])
                        (assert (eq? answer (hit? (append past (list-head suffix n)) t)))))))
                (assert (= 1 (length (possibilities plan q t)))))))
        (do ([i 0 (+ i 1)]) ((= i (vector-length entries)))
          (let* ([history (cdr (vector-ref entries i))] [saved (cons q i)])
            (assert (equal? (scan history) (cons q (decode-tag plan saved))))
            (for-each
              (lambda (record)
                (let ([tag (update-tag plan saved record)] [actual (scan (append history record))])
                  (if tag
                      (assert (equal? actual (cons (car tag) (decode-tag plan tag))))
                      (assert (= -1 (car actual))))))
              (upgrade-records plan)))))))
  (for-each check-bucket (iota (vector-length (upgrade-buckets plan)))))
(for-each verify (list p paired many (plan-upgrade "aba" '("b" "ba" "abab" "" "aa"))
                       (plan-upgrade "aa" '("aa"))))

;; Compare to running the replacement from scratch on independent histories.
(for-each
  (lambda (k)
    (let* ([text (string-append "bbb" (make-string k #\a))]
           [saved (tagged many text)]
           [states (decode-tag many saved)])
      (for-each
        (lambda (pat machine s)
          (let ([resume (eval (scanner-source (vector s (vector-ref machine 1)
                                                      (vector-ref machine 2))))])
            (for-each
              (lambda (suffix)
                (assert (eq? (resume suffix) (naive-search pat (string-append text suffix)))))
              '("" "a" "b" "ba" "aab" "aaab"))))
        menu (cdr (upgrade-machines many)) states)))
  (iota 20))
(display "Upgrade tags, continuations and impossibility witnesses verified.\n")
