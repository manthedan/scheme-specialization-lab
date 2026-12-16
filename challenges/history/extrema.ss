;; The 183-win run used this hand-coded schedule. Never loaded by discovery.
;; A block (h,L,B) represents starts L..B with a common running extremum
;; h from endpoint B onwards. At endpoint j a dominating item closes the
;; block and absorbs its starts. All (start,end) pairs in [L,B] x [B,j)
;; can be charged at once. Push once and pop once per input element.
(define (extrema-program op order value initial coeffs)
  (define (reward width)
    (term+ (term* (car coeffs) (term+ initial width)) (cadr coeffs)))
  (define update
    (let ([span '(- (- j 1) left)])
      (if (eq? op '+)
          ;; An affine reward averages to its value at the mean width.
          (term+ 'best (term* '(* (+ 1 (- born left)) (- j born))
                              (reward (term* 1/2 span))))
          (list op 'best (list op (reward 0) (reward span))))))
  (define keep? (if (eq? order 'min) '(< h v) '(< v h)))
  `(lambda (input)
     ((rec scan (xs) (lambda (j) (lambda (stack) (lambda (best) (lambda (start)
        (let ((done (null? xs))
              (v (if done 0 (let ((item (car xs))) ,value)))
              (h (if (null? stack) 0 (car (car stack)))))
          (if (if (null? stack) #t (if done #f ,keep?))
              (if done best
                  (scan (cdr xs) (+ j 1) (cons (cons v (cons start j)) stack) best (+ j 1)))
              (let ((block (cdr (car stack))) (left (car block)) (born (cdr block)))
                (scan xs j (cdr stack) ,update left)))))))))
      input 0 '() 0 0)))

(define (derive-extrema defs)
  (segment-equation defs
    (lambda (op seed distance next term)
      (define (replace e)
        (cond [(equal? e next) 'h] [(pair? e) (cons (car e) (map replace (cdr e)))] [else e]))
      (derive-require (and (pair? next) (memq (car next) '(min max))
                           (memq 'z (cdr next))) "expected a running extremum")
      (let* ([order (car next)] [v (if (eq? (cadr next) 'z) (caddr next) (cadr next))]
             [value (if (equal? seed v) v (list order seed v))]
             [initial (or distance 0)] [coeffs (derive-linear (replace term) 'distance '(h))])
        (derive-require (and (local-term? v '(item)) (or (equal? seed v) (exact-real? seed)))
                        "start-dependent bound")
        (derived-plan 'extrema-blocks defs (list op order value initial coeffs)
                      (extrema-program op order value initial coeffs))))))
