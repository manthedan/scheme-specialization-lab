(load "regex-lab.ss")

;; Independent semantics on the parsed tree. Carry a set of possible
;; end offsets. Star is a least fixed point, including on nullable bodies.
(define (reference tree text)
  (define n (string-length text))
  (define (ends r starts)
    (cond
      [(eq? r 'empty) starts]
      [(or (eq? r 'dot) (number? r))
       (map add1 (filter (lambda (i)
                           (and (< i n)
                                (or (eq? r 'dot) (= r (char->integer (string-ref text i))))))
                         starts))]
      [(eq? (car r) 'cat) (ends (caddr r) (ends (cadr r) starts))]
      [(eq? (car r) 'or) (union (ends (cadr r) starts) (ends (caddr r) starts))]
      [(eq? (car r) 'star)
       (let loop ([seen starts] [front starts])
         (let ([more (filter (lambda (i) (not (memv i seen))) (ends (caddr r) front))])
           (if (null? more) seen (loop (append seen more) more))))]
      [else (error 'reference "bad expression" r)]))
  (and (memv n (ends tree '(0))) #t))

(define (rejects? thunk) (guard (ex [(error? ex) #t]) (thunk) #f))
(define cases 0)
(define (exercise pattern mode)
  (let* ([p (compile-regex pattern mode)] [start (regex-plan-start p)]
         [raw (regex-plan-fold p)] [finite (regex-plan-finite p)] [f (regex-plan-forward p)]
         [compiled (eval (regex-scheme p))]
         [programs (list (summary-original-source raw) (plan-program raw)
                         (plan-program finite) (regex-program p))])
    (assert (verified-updates? raw))
    (assert (if (bit-forward? f) (verified-bit-forward? finite f) (verified-forward? finite f)))
    (let loop ([s ""] [depth 4])
      (let* ([xs (regex-input s)] [expected (reference (caar start) s)]
             [split (quotient (string-length s) 2)]
             [mid (regex-feed p (regex-initial p) (substring s 0 split))]
             [end (regex-feed p mid (substring s split (string-length s)))])
        (unless (and (eq? expected (guest-result (guest-call regex-interpreter xs start)))
                     (for-all (lambda (program) (eq? expected (guest-result (guest-call program xs))))
                              programs)
                     (eq? expected (compiled s))
                     (eq? expected (regex-finish? p end)))
          (error 'regex "mismatch" pattern mode s expected))
        (set! cases (+ 1 cases)))
      (when (> depth 0)
        (for-each (lambda (c) (loop (string-append s c) (- depth 1))) '("a" "b" "!"))))))
(for-each (lambda (pat) (exercise pat 'full))
          '("" "a" "ab|b" "a|bc" "ab*" "a+b" "a?b" "a*b" "a*a*b" "a*a*a*b"
            "(a|aa)*b" "(a*)*b" "(a?)*b" "((a|)*)*" "(|b)*" "(a?b?)*" "()*" "(a*)+"
            "a.b" ".*.*b" "(ab|ba)*" "(ab|a)+b?" "(a|b)*abb" ".*a.." "a|ab" "(a|b)*a(a|b)(a|b)"
            "a?b?c?d?e?f?g?h?i?" "a......|a*|b*|!"))
(for-each (lambda (pat) (exercise pat 'search)) '("" "ab" "a*b" "a|ba" "a+" "(ab)*a" "a.b"))

;; Parser and match-mode checks independent of the tree oracle.
(for-each
  (lambda (case)
    (let ([pattern (car case)] [mode (cadr case)] [s (caddr case)] [b (cadddr case)])
      (assert (eq? b (regex-interpret pattern s mode)))
      (assert (eq? b (regex-match? (compile-regex pattern mode) s)))))
  '(("a|bc" full "bc" #t) ("a|bc" full "ac" #f) ("a|bc" full "a" #t)
    ("a*b" full "cab!" #f) ("a*b" search "cab!" #t)
    ("λ+" full "λλλ" #t) ("λ." full "λ🐙" #t) ("λ." full "λ" #f)
    ("." full "\n" #t) ("a\\*b" full "a*b" #t) ("\\(\\)" full "()" #t)
    ("a\\.b" full "axb" #f) ("\\\\" full "\\" #t) ("(a*)*b" full "b" #t)))
(for-each (lambda (pat) (assert (rejects? (lambda () (compile-regex pat)))))
          '("(" "a)" "a**" "*a" "a?+" "a\\" "a{2}" "[ab]" "\\1" "\\w" "(?=a)" "^a$"))
(assert (rejects? (lambda () (compile-regex "a" 'unsupported))))
(assert (rejects? (lambda () (compile-regex (make-string 65 #\a)))))

;; A finite right fold can be much smaller than the explicit forward
;; graph. Derive a 32-bit register without constructing 2^32 states.
(define (lookback m) (compile-regex (string-append ".*a" (make-string (- m 1) #\.))))
(let* ([p (lookback 32)] [f (regex-plan-forward p)] [native (eval (regex-scheme p))]
       [q (regex-plan-finite p)] [state (regex-feed p (regex-initial p) "a")])
  (assert (= 34 (finite-state-count q)))
  (assert (verified-bit-forward? q f))
  (assert (= 32 (vector-length (bit-forward-rows f))))
  (assert (not (regex-finish? p state)))
  (assert (regex-finish? p (regex-feed p state (make-string 31 #\b))))
  (assert (not (regex-finish? p (regex-feed p state (make-string 32 #\b)))))
  (assert (not (verified-bit-forward? q
                 (make-bit-forward (bit-forward-layout f) (bit-forward-cuts f)
                                   1 (bit-forward-rows f) (bit-forward-output f)))))
  (do ([i 0 (+ i 1)]) ((= i 70))
    (let* ([s (string-append "xaaa" (make-string i #\b))]
           [answer (and (>= i 29) (<= i 31))])
      (assert (eq? (native s) answer))
      (assert (eq? (regex-match? p s) answer)))))
;; Feed all 512 possible last-nine histories through the emitted updates.
(let* ([p (lookback 9)] [ids (make-eqv-hashtable)])
  (do ([word 0 (+ word 1)]) ((= word 512))
    (let* ([s (list->string (map (lambda (i) (if (bitwise-bit-set? word i) #\a #\b)) (iota 9)))]
           [state (regex-feed p (regex-initial p) s)])
      (hashtable-set! ids state #t)
      (assert (eq? (odd? word) (regex-finish? p state)))))
  (assert (= 512 (hashtable-size ids))))

;; The finite analysis has a 16-cut budget. The checked fold remains
;; available and native code still scans in linear time for fixed source.
(let* ([literal "abcdefghijklmnopq"] [p (compile-regex literal)] [native (eval (regex-scheme p))])
  (assert (not (regex-plan-finite p)))
  (assert (regex-match? p literal))
  (assert (native literal))
  (assert (not (native "abcdefghijklmnopr")))
  (assert (rejects? (lambda () (regex-initial p)))))

;; A false output bit must invalidate a proposed forward table.
(let* ([p (compile-regex "a*b")] [f (regex-plan-forward p)]
       [incorrect (make-forward (forward-masks f) (forward-cuts f) (forward-moves f)
                               (vector-map not (forward-answers f)))])
  (assert (not (verified-forward? (regex-plan-finite p) incorrect)))
  (for-each (lambda (pat)
              (let ([q (compile-regex pat)])
                (assert (equal? (regex-program q) (regex-program p)))
                (assert (equal? (regex-scheme q) (regex-scheme p)))))
            '("a*a*b" "a*a*a*b" "(a|aa)*b" "(a*)*b")))

;; Mix alone retains superlinear growth. Discovery changes it before
;; any determinization, forward conversion, or native code generation.
(let* ([p (compile-regex "a*a*b")] [raw (regex-plan-fold p)])
  (define (cost f n) (cadr (measure (guest-call f (make-list n 97)) morning '=)))
  (define (growth f) (/ (cost f 64) (cost f 32)))
  (assert (> (growth (summary-original-source raw)) 7/2))
  (assert (< (growth (plan-program raw)) 2))
  (assert (< (growth (regex-program p)) 2)))

;; No regex syntax in the resumption linker. Stage another interpreter
;; which alternates two symbolic configurations as it consumes items.
(let* ([language '(cond
                    [(eq? s 'even)
                     (later if (later null? x) (lift '#t) (later again (later cdr x) (lift 'odd)))]
                    [else
                     (later if (later null? x) (lift '#f) (later again (later cdr x) (lift 'even)))])]
       [c (specialize-resumptions (resumption-compiler language) 'even)]
       [plan (finite-summary (discover (resumptions-source c)))]
       [f (forward-stream plan)])
  (assert (= 2 (length (resumptions-entries c))))
  (do ([n 0 (+ n 1)]) ((= n 10))
    (let ([xs (make-list n 3)])
      (assert (eq? (even? n) (guest-result (guest-call (resumable-program language) xs 'even))))
      (assert (eq? (even? n) (guest-result (guest-call (forward-program f) xs)))))))
(printf "Regex checks passed on ~d short inputs, 512 distinct histories, a 32-bit delay and a second interpreter.~%" cases)
