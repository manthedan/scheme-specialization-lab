;; The slot for f stores sum_h f(h), with one h per path to this
;; point. Combine all siblings *before* asking for any new coordinates.
(define (branch-pull model f paths)
  (fold-left (lambda (out args)
               (branch-limit (p+ out (branch-subst f (map cons (branch-model-vars model) args)))))
             '() paths))

;; Separate arbitrary incoming data from the variables that summarize
;; the histories. Each coefficient of item^k is a state polynomial.
(define (branch-coefficients p)
  (fold-left
    (lambda (groups t)
      (let* ([state (remq 'item (car t))] [k (- (length (car t)) (length state))]
             [old (assv k groups)] [term (poly-term state (cdr t))])
        (if old (cons (cons k (p+ (cdr old) term)) (remq old groups))
            (cons (cons k term) groups))))
    '() p))

(define-record-type moments (fields basis initial rows))
(define (moment-initial model basis)
  (let ([env (map cons (branch-model-vars model) (map pconst (branch-model-initial model)))])
    (map (lambda (p) (p-number (branch-subst p env))) basis)))

(define (derive-moments model bound)
  (define rows '())
  ;; Exact row reduction. A pivot eliminated here stays zero in all
  ;; subsequent rows. Keep combinations such as (left - right)^2 intact.
  (define (observe p)
    (let loop ([q p] [bs rows] [i 0] [answer '()])
      (cond [(null? q) answer]
            [(null? bs)
             (when (>= i bound) (branch-bad "moment basis limit" bound))
             (let ([scale (if (and (> i 0) (null? (cdr q))) (cdar q) 1)])
               (set! rows (append rows (list (pscale (/ 1 scale) q))))
               (p+ answer (pscale scale (pvar (slot-name i)))))]
            [else
             (let* ([b (car bs)] [t (assoc (caar b) q)]
                    [k (if t (/ (cdr t) (cdar b)) 0)])
               (loop (branch-limit (p- q (pscale k b))) (cdr bs) (+ 1 i)
                     (p+ answer (pscale k (pvar (slot-name i))))))])))
  (define parts (branch-leaves (branch-model-tree model)))
  (define (update f paths)
    (fold-left
      (lambda (out pair)
        (let ([power (poly-term (make-list (car pair) 'item) 1)])
          (branch-limit (p+ out (branch-product power (observe (cdr pair)))))))
      '() (branch-coefficients (branch-pull model f paths))))
  (observe (branch-model-goal model))
  (let close ([i 0] [acc '()])
    (if (= i (length rows))
        (make-moments rows (moment-initial model rows) (reverse acc))
        (let* ([f (list-ref rows i)]
               ;; Fixed order, even with an implementation that evaluates
               ;; map callbacks in an unspecified order.
               [actions (fold-left (lambda (out paths) (cons (update f paths) out)) '() parts)])
          (close (+ 1 i) (cons (reverse actions) acc))))))

;; Check the identities over symbolic variables, independently of
;; search order, elimination pivots and coefficient grouping.
(define (verify-moments model result)
  (guard (e [else #f])
    (let* ([basis (moments-basis result)] [rows (moments-rows result)]
           [env (cons (cons 'item (pvar 'item)) (map cons (map slot-name (iota (length basis))) basis))]
           [leaves (branch-leaves (branch-model-tree model))])
      (and (eq? (branch-model-mode model) 'sum)
           (equal? (branch-model-goal model) (if (null? basis) '() (car basis)))
           (equal? (moments-initial result) (moment-initial model basis))
           (= (length basis) (length rows))
           (for-all
             (lambda (f row)
               (and (= (length leaves) (length row))
                    (for-all (lambda (paths p)
                               (and (for-all (lambda (t)
                                               (= 1 (length (remq 'item (car t))))) p)
                                    (equal? (branch-pull model f paths) (branch-subst p env))))
                             leaves row)))
             basis rows)))))

;; Reuse the existing summary tuple convention. The generated loop
;; consumes the list from left to right, retaining no recursive stack.
(define (moment-step model result)
  (define (select row)
    (let walk ([tree (branch-model-tree model)] [vs row])
      (if (eq? (car tree) 'paths) (poly-code (car vs) values)
          (let* ([n (length (branch-leaves (caddr tree)))]
                 [a (walk (caddr tree) (list-head vs n))]
                 [b (walk (cadddr tree) (list-tail vs n))])
            (if (equal? a b) a (list 'if (cadr tree) a b))))))
  (summary-step-source
    (vector 'path-moments #f (moments-basis result) (map select (moments-rows result)))))
