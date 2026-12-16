(load "lisp/domains/engine.ss")
(load "lisp/domains/numeric.ss")
(load "lisp/domains/polyhedra.ss")
(load "lisp/domains/regular.ss")
(load "lisp/domains/structures.ss")
(load "lisp/domains/collections.ss")
(define standard-domains
  (list interval-domain congruence-domain symbolic-domain polyhedra-domain
        regular-domain tree-domain shape-domain polynomial-domain collections-domain))
(current-domains standard-domains)
