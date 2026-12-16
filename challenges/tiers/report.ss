;; The machine-readable rows preserve raw costs, including both growth
;; sweeps. The Markdown table links each row to the submitted program.
(define (cohort-rows rows c)
  (filter (lambda (r) (or (eq? c 'all) (eq? (cadr r) c))) rows))
(define (tier-rows rows tier)
  (filter (lambda (r) (or (eq? tier 'total) (eq? (caddr r) tier))) rows))
(define (counts rows)
  (define (status r) (list-ref r 11))
  (define (win? r) (eq? (status r) 'win))
  (define (base? r) (eq? (list-ref r 9) 'base))
  (define (growth? r) (memq (status r) '(win no-saving)))
  (define (count pred) (length (filter pred rows)))
  (list (length rows) (count base?) (count (lambda (r) (and (base? r) (growth? r))))
        (count (lambda (r) (and (base? r) (win? r))))
        (count (lambda (r) (list-ref r 9))) (count growth?) (count win?)
        (count (lambda (r) (and (not (base? r)) (win? r))))))
(define (each-summary rows emit)
  (for-each
    (lambda (cohort)
      (let ([subset (cohort-rows rows cohort)])
        (for-each (lambda (tier)
                    (let ([rs (tier-rows subset tier)])
                      (unless (null? rs) (apply emit cohort tier (counts rs)))))
                  (append difficulties '(total)))))
    (if (and (pair? (cohort-rows rows 'new)) (pair? (cohort-rows rows 'legacy)))
        '(new legacy all) (list (cadar rows)))))
(define (display-summary rows)
  (printf "~%                         Base compiler        With saved lessons~%")
  (printf "Cohort   Tier    Tasks   Plans Growth Wins    Plans Growth Wins   Extra wins~%")
  (each-summary rows
    (lambda args
      (apply printf "~8a ~7a ~5d   ~5d ~6d ~4d    ~5d ~6d ~4d   ~10d~%" args))))
(define (source-link r)
  (let* ([name (car r)] [group (list-ref r 3)]
         [path (cond [(eq? (cadr r) 'new) (format "challenges/tiers/~a.scm" (caddr r))]
                     [(eq? group 'pilot) (cadr (assq name challenges))]
                     [else (format "challenges/arena/~a.scm" group)])]
         [needle (format "(~a " name)]
         [line (if (eq? group 'pilot) 1
                   (call-with-input-file path
                     (lambda (p)
                       (let loop ([i 1])
                         (let ([s (get-line p)])
                           (when (eof-object? s) (error 'link "missing source" name path))
                           (if (and (> (string-length s) (string-length needle))
                                    (string=? needle (substring s 1 (+ 1 (string-length needle)))))
                               i (loop (+ 1 i))))))))])
    (format "[~a](../../~a#L~a)" name path line)))
(define (work-ratio r)
  (if (list-ref r 8)
      (format "~,2f×" (inexact (/ (list-ref r 7) (list-ref r 8)))) "—"))
(define (write-report rows p)
  (define (out fmt . args) (apply fprintf p fmt args))
  (out "# Tiered Scheme results~%~%")
  (out "[Highlights and history](../../reports/tiers/REPORT.md) · [How to run and read this benchmark](../../TIERS.md) · [Raw measurements](../../challenges/tiers/baseline.scm)~%~%")
  (out "Base counts the selected plans produced by compiler passes. With lessons includes the saved rules, which run before the final search. Each group shows correct plans, growth passes and wins. A win must also cost less on the shared input.~%~%")
  (out "| Cohort | Tier | Tasks | Base plans | Growth | Wins | With lessons | Growth | Wins | Extra wins |~%")
  (out "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |~%")
  (each-summary rows
    (lambda args (apply out "| ~a | ~a | ~d | ~d | ~d | ~d | ~d | ~d | ~d | +~d |~%" args)))
  (out "~%A star marks a plan from the saved library. Work counts use the same input and include guest transitions and collection charges. Ratio is original work divided by generated work. A dash means the compiler declined. Select a name to read the program.~%")
  (for-each
    (lambda (cohort)
      (for-each
        (lambda (tier)
          (out "~%## ~a · ~a~%~%" (if (eq? cohort 'new) "New" "Legacy") (string-titlecase (symbol->string tier)))
          (out "| Program | Family | Target | n | Original | Generated | Ratio | Plan | Outcome |~%")
          (out "| --- | --- | --- | ---: | ---: | ---: | ---: | --- | --- |~%")
          (for-each
            (lambda (r)
              (out "| ~a | ~a | ~a | ~a | ~a | ~a | ~a | ~a~a | ~a |~%"
                   (source-link r) (list-ref r 3) (list-ref r 5) (list-ref r 6) (list-ref r 7)
                   (or (list-ref r 8) "—") (work-ratio r) (or (list-ref r 10) "—")
                   (if (eq? (list-ref r 9) 'lesson) " ★" "") (list-ref r 11)))
            (tier-rows (cohort-rows rows cohort) tier)))
        difficulties))
    '(new legacy)))
