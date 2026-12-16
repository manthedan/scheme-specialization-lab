;; Decision-tree interpreter. The tree is static. The three truth
;; values (candidate below, equal, above the query) arrive at runtime.
(cond
  [(eq? (car s) 'leaf) (lift (cadr s))]
  [(eq? (car s) 'equal) (later if (later cadr x) (walk (cadr s)) (walk (caddr s)))]
  [(eq? (car s) 'below) (later if (later car x) (walk (cadr s)) (walk (caddr s)))]
  [else (later if (later caddr x) (walk (cadr s)) (walk (caddr s)))])
