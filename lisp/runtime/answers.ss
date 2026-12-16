;; 'generate' comes from (run (mix mix-source mix-source)). Only the
;; trusted interpreter passes through host compilation. Runtime values
;; go to the generated compiler as data, and its output to the guest CEK.
(define live-answer-language (read-one "lisp/runtime/answer.scm"))
(define live-answer-compiler (run (generate live-answer-language)))

(define (live-answer-terms vars polynomial)
  (let ([positions (map (lambda (v i) (cons v (make-list i #t))) vars (iota (length vars)))])
    (map (lambda (term)
           (cons (cdr term) (map (lambda (v) (lookup v positions)) (car term))))
         polynomial)))

;; At full rank the left block of the augmented matrix is the identity
;; up to row order. The last column gives the coefficients of the answer
;; in the original moment basis. Compile away the basis and the matrix.
(define (live-answer-body model proof rows)
  (let ([basis (moments-basis (live-proof-moments proof))])
    (and (= (length rows) (length basis))
         (let ([p (fold-left (lambda (sum row)
                               (p+ sum (pscale (car (last-pair row)) (list-ref basis (car row)))))
                             '() rows)])
           (live-answer-compiler (live-answer-terms (branch-model-vars model) p))))))
