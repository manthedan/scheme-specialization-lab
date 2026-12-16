(load "experiments.ss")
(load "challenges/manifest.ss")
(load "challenges/common.ss")
;; Complement the two fixed sweeps without changing the scored dataset.
;; No original recursion is needed here. Each family has a closed answer.
(define (entry group name)
  (list-ref (assq name (read-one (format "challenges/arena/~a.scm" group))) 4))
(define (sweep name src sizes growth input answer)
  (let* ([program (plan-program (discover src))]
         [costs (map (lambda (n)
                       (let ([r (challenge-work program (list (input n)))])
                         (unless (equal? (car r) (answer n))
                           (error 'stress "wrong answer" name n (car r) (answer n)))
                         (cadr r))) sizes)])
    (unless (within-target? growth costs) (error 'stress "growth regression" name costs))
    (printf "~a  n = ~a  work = ~a  final answer = ~a~%" name sizes costs (answer (caddr sizes)))))
(define (ascending n) (map add1 (iota n)))
(define (pairs n) (quotient (* n (- n 1)) 2))
(sweep 'increasing (entry 'order 'increasing-subsequence) '(1024 2048 4096) 'n-log-n ascending values)
(sweep 'inversions (read-one "challenges/inversions.scm") '(1024 2048 4096) 'n-log-n
       (lambda (n) (reverse (ascending n))) pairs)
(sweep 'odd-target (read-one "challenges/subset.scm") '(2500 5000 10000) 'linear
       (lambda (n) (make-list n 2)) (lambda (n) #f))
(sweep 'zero-runs (entry 'beyond 'zero-sum-slices) '(1024 2048 4096) 'linear
       (lambda (n) (make-list n 0)) (lambda (n) (pairs (+ 1 n))))
(sweep 'no-triple (entry 'beyond 'three-sum) '(64 128 256) 'square ascending (lambda (n) #f))
