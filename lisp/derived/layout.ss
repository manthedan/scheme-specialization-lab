;; Synthesize a functional list expression for one step of a group-by.
;; Input records have distinct keys. An invariant is a set of permissible
;; comparisons between ANY earlier and later record. The search sees only
;; the per-key transfer table. No user function or reward is available.
;;
;; A pending singleton enters the reduction. Each old record either
;; remains intact or contributes to the incoming group. Try all trees
;; with up to two constructors and one optional structural recursion.
;; "both" accounts for the old record and combines its summary with new.
(define (layout-terms depth)
  (append '(nil rows tail (recur new) (recur both))
          (if (zero? depth) '()
              (apply append
                (map (lambda (v) (map (lambda (t) (list 'cons v t)) (layout-terms (sub1 depth))))
                     '(old new both))))))
(define layout-language (layout-terms 2))
(define (layout-ordered? mask records)
  (or (null? records)
      (and (for-all (lambda (b) (memq (rel-of (caar records) (car b)) mask)) (cdr records))
           (layout-ordered? mask (cdr records)))))
(define (layout-join? table h k) (eq? (cdr (assq (rel-of h k) table)) 'join))

;; Symbolic records carry unique provenance tokens. A recursive call's
;; inductive contract is the exact transformed bag in the required order.
;; For an unordered result either permutation is possible on a singleton
;; tail. Check both. Every nonrecursive suffix is passed through verbatim
;; or omitted. Consequently a violation has an empty or one-element tail
;; witness: loss, duplication, wrong key or a bad pair across the boundary.
(define (layout-check? term mask table row)
  (define pending (list (car row) 'p))
  (define old (and (pair? (cdr row)) (list (cadr row) 'h)))
  (define suffix (if (= 3 (length row)) (list (list (caddr row) 'y)) '()))
  (define rows (if old (cons old suffix) '()))
  (define (combine a b) (cons (car a) (list-sort (lambda (x y) (string<? (symbol->string x) (symbol->string y))) (append (cdr a) (cdr b)))))
  (define (target r ps)
    (if (null? r) (list ps)
        (if (layout-join? table (caar r) (car ps))
            (target (cdr r) (combine ps (car r)))
            (cons (car r) (target (cdr r) ps)))))
  (define (element x)
    (case x [(new) pending] [(old) old]
          [(both) (and old (layout-join? table (car old) (car pending)) (combine pending old))]))
  (define (outputs t)
    (cond [(eq? t 'rows) (list rows)] [(eq? t 'tail) (and old (list suffix))]
          [(eq? t 'nil) (list '())]
          [else
           (let ([v (element (cadr t))])
             (and v
                  (case (car t)
                    [(cons) (let ([rs (outputs (caddr t))])
                              (and rs (map (lambda (xs) (cons v xs)) rs)))]
                    [(recur)
                     (and old
                          (let ([rs (target suffix v)])
                            (filter (lambda (xs) (layout-ordered? mask xs))
                                    (list rs (reverse rs)))))])))]))
  (define (bag xs) (list-sort (lambda (a b) (< (car a) (car b))) xs))
  (let ([expect (bag (target rows pending))] [results (outputs term)])
    (and (pair? results)
         (for-all (lambda (r) (and (layout-ordered? mask r) (equal? (bag r) expect))) results))))

(define (layout-cost term)
  ;; With potential = number of live records a recursive step is paid
  ;; for only if it eliminates a record. Retaining one can rescan it.
  (cond [(symbol? term) 0]
        [(eq? (car term) 'recur) (if (eq? (cadr term) 'both) 1 2)]
        [else (layout-cost (caddr term))]))
(define (layout-search table mask)
  (define (witnesses cmp)
    (if (eq? cmp 'empty) '((0))
        (let ([rows (filter (lambda (r) (eq? cmp (rel-of (cadr r) (car r)))) rel-triples)])
          (append (map (lambda (r) (list-head r 2)) rows)
                  (filter (lambda (r) (memq (rel-of (cadr r) (caddr r)) mask)) rows)))))
  (define (solve cmp)
    (let* ([tests (witnesses cmp)]
           [valid (filter (lambda (e) (for-all (lambda (w) (layout-check? e mask table w)) tests))
                          layout-language)])
      (and (pair? valid)
           (cons cmp (car (list-sort (lambda (a b) (< (layout-cost a) (layout-cost b))) valid))))))
  (let ([rules (map solve (cons 'empty rel-cases))])
    (and (for-all values rules)
         (list mask (if (exists (lambda (r) (= (layout-cost (cdr r)) 2)) rules)
                        'rescan 'linear) rules))))
(define (layout-options table)
  (filter values (map (lambda (mask) (layout-search table mask)) '((< >) (<) (>)))))
