;; Candidate selection, closure, decoder search, and lowering all run
;; inside the guest. A miss is explicit and never triggers an unbounded
;; search. The two counters bound one trial and the entire search.
(lambda (probes)
  (lambda (search)
    (lambda (resolve)
      (lambda (lower)
        (lambda (machine)
          (lambda (limit)
            (lambda (budget)
              (let ((goal (car machine)) (ops (cdr machine))
                    (seen?
                     (rec seen (xs)
                       (lambda (m)
                         (if (null? xs) #f
                             (if (= m (caddr (car xs))) #t (seen (cdr xs) m))))))
                    (finish
                     (rec reverse (xs)
                       (lambda (ys)
                         (if (null? xs) ys (reverse (cdr xs) (cons (car xs) ys))))))
                    (next
                     (rec try (xs)
                       (lambda (left)
                         (lambda (history)
                           (if (if (null? xs) #t (= left 0))
                               (cons (finish history '()) #f)
                               (let ((probe (car xs)) (seed (caddr probe)))
                                 (if (seen? history seed) (try (cdr xs) left history)
                                     (let ((trial (search (cons seed ops) 'probe (min limit left)))
                                           (n (car trial)) (facts (cdr trial))
                                           (decoder (if facts (resolve facts goal) #f))
                                           (status (if facts (if decoder 'proved 'uncovered) 'limit))
                                           (entry (list (car probe) (cadr probe) seed n status))
                                           (log (cons entry history)))
                                       (if decoder
                                           (cons (finish log '()) (cons facts (lower machine facts)))
                                           (try (cdr xs) (- left n) log)))))))))))
                ;; An empty observation needs no predicates at all.
                (if (= goal 0) (cons '() (cons '() (lower machine '())))
                    (next (probes machine) budget '()))))))))))
