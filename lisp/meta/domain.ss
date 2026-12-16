;; Synthesize an exact sublattice of bit sets. Start with the partition
;; induced by live values. If a block's image cuts a class, split it.
;; A stable partition represents every future union without loss.
(define-record-type grouping (fields classes rows))
(define (each-bit mask combine initial)
  (let loop ([m mask] [a initial])
    (if (zero? m) a
        (let ([i (bitwise-first-bit-set m)])
          (loop (bitwise-copy-bit m i 0) (combine i a))))))
(define (image-of table mask)
  (each-bit mask (lambda (i out) (bitwise-ior out (vector-ref table i))) 0))
(define (refine-classes classes mask)
  (fold-right (lambda (c rest)
                (let ([a (bitwise-and c mask)])
                  (if (or (zero? a) (= a c)) (cons c rest)
                      (cons a (cons (- c a) rest))))) '() classes))
(define (pack-classes classes bits)
  (fold-right (lambda (c a) (+ (* 2 a) (if (possible? c bits) 1 0))) 0 classes))
(define (unpack-classes classes bits)
  (image-of (list->vector classes) bits))
(define (verified-grouping? rows live g)
  (guard (ex [else #f])
    (let* ([classes (grouping-classes g)] [k (length classes)] [n (length rows)]
           [masks (list->vector classes)] [all (- (singleton n) 1)])
      (and (for-all (lambda (c) (and (in-mask? c n) (positive? c))) classes)
           (= all (apply bitwise-ior 0 classes) (apply + 0 classes))
           (for-all (lambda (s) (= s (image-of masks (pack-classes classes s)))) live)
           (for-all
             (lambda (c small)
               ;; Check each original edge by enumeration in the supplied
               ;; row order, independently of the refinement worklist.
               (and (in-mask? small k)
                    (= (image-of masks small)
                       (fold-left (lambda (out row i)
                                    (if (bitwise-bit-set? c i) (bitwise-ior out row) out))
                                  0 rows (iota n)))))
             classes (grouping-rows g))))))
(define (discover-grouping rows live)
  (let* ([n (length rows)] [table (list->vector rows)]
         [initial (fold-left refine-classes (list (- (singleton n) 1)) live)])
    (define (image c) (image-of table c))
    (let loop ([classes initial] [queue initial])
      (if (null? queue)
          (let ([g (make-grouping classes
                     (map (lambda (c) (pack-classes classes (image c))) classes))])
            (unless (verified-grouping? rows live g) (error 'grouping "simulation failed"))
            g)
          (let* ([more (refine-classes classes (image (car queue)))]
                 [fresh (filter (lambda (c) (not (memv c classes))) more)])
            ;; Old images stay representable under every refinement.
            (loop more (append fresh (cdr queue))))))))
