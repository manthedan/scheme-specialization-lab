;; The authored bounds are in COMPLEXITY.md. Join them to the benchmark
;; results and the matching historical portfolio. Use make tiers for current scores.
(load "experiments.ss")
(load "challenges/manifest.ss")
(define (split line sep)
  (let loop ([i 0] [start 0] [parts '()])
    (cond [(= i (string-length line)) (reverse (cons (substring line start i) parts))]
          [(char=? (string-ref line i) sep)
           (loop (+ i 1) (+ i 1) (cons (substring line start i) parts))]
          [else (loop (+ i 1) start parts)])))
(define (starts? s t)
  (and (>= (string-length s) (string-length t)) (string=? (substring s 0 (string-length t)) t)))
(define (esc s)
  (with-output-to-string
    (lambda ()
      (string-for-each
        (lambda (c)
          (case c [(#\&) (display "&amp;")] [(#\<) (display "&lt;")]
                  [(#\>) (display "&gt;")] [(#\") (display "&quot;")] [else (write-char c)])) s))))
(define (as-code t)
  (esc (with-output-to-string (lambda () (parameterize ([pretty-line-length 68]) (pretty-print t))))))
(define (part s) (substring s 1 (- (string-length s) 1)))
(define (lines path) (split (call-with-input-file path get-string-all) #\newline))
(define primary (read-one "challenges/baseline.scm"))
(define arena (read-one "challenges/arena-baseline.scm"))
(define extra (read-one "challenges/extra-baseline.scm"))
(define (rows tag data)
  (map (lambda (r i)
         (let* ([n (car r)] [file (if (eq? tag 'P) (cadr (assq n challenges))
                                      (format "challenges/arena/~a.scm" (cadr r)))]
                [src (if (eq? tag 'P) (read-one file) (list-ref (assq n (read-one file)) 4))]
                [vals (if (eq? tag 'P) (cdr r) (cddr r))])
           (list n (format "~a~2,'0d" tag (+ i 1)) file src vals)))
       data (iota (length data))))
(define entries (append (rows 'P primary) (rows 'A arena) (rows 'B extra)))
(define seen '())
(define (render-row fields)
  (let* ([id (car fields)] [link (cadr fields)] [s (split link #\])]
         [name (string->symbol (substring (car s) 1 (string-length (car s))))]
         [loc (split (part (cadr s)) #\#)] [row (assq name entries)]
         [source (list-ref row 3)] [values (list-ref row 4)]
         [n (list-ref values 2)] [base (list-ref values 3)] [cost (list-ref values 4)]
         [plan (guard (ex [(discovery-miss? ex) #f]) (discover-before-derived source))]
         [state (cond [(not cost) "unsupported"] [(< cost base) "win"] [else "slower"])]
         [tag (if plan (vector-ref plan 0) 'unsupported)])
    (unless (and (not (memq name seen)) (equal? id (cadr row)) (equal? (car loc) (caddr row))
                 (eq? (not plan) (not cost)) (eq? (not cost) (equal? (cadddr fields) "No plan"))
                 (or (not plan) (and (eq? (car values) 'pass)
                                      (or (char=? (string-ref id 0) #\P) (eq? tag (list-ref values 5))))))
      (error 'report "review annotation, plan and baseline" name))
    (set! seen (cons name seen))
    (printf "<tbody data-state='~a' data-plan='~a'><tr class='row'>" state tag)
    (printf "<th scope='row'><button aria-expanded='false' aria-controls='~a'><small>~a</small>~a</button></th>" id id name)
    (printf "<td class='naive'>~a</td><td class='special'>~a</td><td class='why'>~a</td>"
            (esc (caddr fields)) (esc (cadddr fields)) (esc (list-ref fields 4)))
    (printf "<td class='ratio'>~a</td></tr>" (if cost (format "~,2f×" (/ base cost)) "—"))
    (printf "<tr id='~a' class='more' hidden><td colspan='5'><div class='meta'>~a · n = ~a · Original ~a~a</div>"
            id tag n base (if cost (format " · Generated ~a" cost) " · No generated program"))
    (printf "<div class='code'><div><h4>Original Scheme</h4><pre>~a</pre>" (as-code source))
    (when plan
      (printf "<h4>Discovered plan</h4><pre>~a</pre>" (as-code (plan-report plan))))
    (display "</div>")
    (when plan (printf "<div><h4>Generated guest program</h4><pre>~a</pre></div>" (as-code (plan-program plan))))
    (display "</div></td></tr></tbody>\n")))
(define (build)
  (let ([active? #f] [done? #f])
    (for-each
      (lambda (line)
        (cond [done? (void)]
              [(equal? line "## Derivations and limits") (set! done? #t)]
              [(starts? line "## ")
               (when active? (display "</table></section>"))
               (set! active? #t)
               (printf "<section><h2>~a</h2><table><thead><tr><th>Program</th><th>Naive time</th><th>Specialized time</th><th>Reason</th><th>Work ratio</th></tr></thead>\n"
                       (esc (substring line 3 (string-length line))))]
              [(and active? (starts? line "| ") (not (starts? line "| ID ")))
               (render-row (map part (list-head (cdr (split line #\|)) 5)))]))
      (lines "COMPLEXITY.md"))
    (display "</table></section>"))
  (unless (= (length seen) (length entries) 160) (error 'report "incomplete table")))
(define document
  (with-output-to-string
    (lambda ()
      (for-each (lambda (line) (if (string=? line "<!-- TABLES -->") (build) (display line)) (newline))
                (lines "challenges/report.html")))))
(call-with-output-file "out/complexity.html" (lambda (p) (display document p)) 'replace)
(printf "Verified ~a programs against source, plans and baseline measurements.~%" (length seen))
