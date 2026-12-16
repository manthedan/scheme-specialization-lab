# What does a program need to remember?

Run **`make domains`** to see proofs, derived update equations, interpreter
counts and a restored closure. Run **`make explore`** to try the forms
below. **`make test`** includes the differential and algebraic checks.

For ordinary recursive Scheme functions, see
[From plain recursion to a dynamic program](RECURSION.md). The same
`incrementalize` entry point handles both kinds of input.

## Give the compiler a new problem

Suppose the score of a list is the sum of each item times the square of
its zero-based index. A new item goes on the front. Its own weight is
zero, but **every existing item moves**.

```scheme
(define score '(sum (map-indexed (lambda (i v) (* (square i) v)) xs)))
(define p (incrementalize score 'cons))
(map (lambda (b) (poly-code b values)) (summary-basis p))
(pretty-print (summary-updates p))
(pretty-print (summary-step-source p))
```

The rows and updates give a three-number representation of the list.
Each right-hand side uses the **old** state. Here `a` is the new item.

| Slot | Meaning | Next value |
|---|---|---|
| s0 | Σ i² xᵢ | s0 + s1 |
| s1 | Σ (2i + 1) xᵢ | s1 + 2 s2 + a |
| s2 | Σ xᵢ | s2 + a |

Where did the middle row come from? The old item at index i gains
weight (i + 1)² − i² = 2i + 1. That observation also changes on
insertion. Its weight increases by 2, so the compiler needs the sum of
the old items too. A further shift leaves a constant weight unchanged.

```scheme
(define old (summarize p '(1 2 3)))
(summary-read p old)                      ; 14
(summary-read p (summary-push p 7 old))   ; 36
(summary-read p (summary-push p 99 old))  ; 36
(verified-updates? p)                     ; #t
```

The two futures **have different states** even though they both return
36. Insert another item into each and their answers diverge. Saving only
the answer loses information needed for a future update.

### Use the derived representation for abstract interpretation

```scheme
(define producer '(cons (random 6) '(1 2 3)))
(using-domains (cons (summary-domain 'weight p) standard-domains)
  (lambda ()
    (let ((slots (component (analyze producer) 'weight)))
      (list (map (lambda (v) (component v 'interval)) slots)
            (ai-constant (summary-fact p slots))))))
; (((36 . 36) (34 . 39) (6 . 11)) 36)

(specialize-summary p producer)
; (let ((v1 (random 6))) 36)
```

The derived domain runs the synthesized arithmetic on *abstract* slots.
Two slots vary. The readout is constant for all six possibilities, so
the residual program can discard the list and arithmetic while keeping
the draw. If the answer is uncertain, `specialize-summary` returns a
call to the original batch program. Run either result with `start`.

## Variance from the definition

```scheme
(define variance (read-one "examples/variance.lisp"))
; (let ((average (mean xs)))
;   (mean (map (lambda (v) (square (- v average))) xs)))
(define v (incrementalize variance 'cons))
(summary-updates v)
; ((+ item s0) (+ 1 s1) (+ (* item item) s2))
(summary-read v (summarize v '(1 2 3)))                  ; 2/3
(guest-result (guest-call (batch-source variance) '(1 2 3))) ; 2/3
```

The mean is constant during the inner traversal. Expanding the square
and grouping by powers of that constant leaves sums of items, ones and
squared items. Replacing the square with a cube discovers four slots.
A score like the sum of x² − x needs only **one** slot because the whole
combination is already closed under prepending.

For variance **after every insertion**, rebuilding each answer scans
1 + 2 + … + n elements. For a fixed query, the derived program does
a fixed number of arithmetic operations per insertion and read. Total
work drops from Θ(n²) to Θ(n) in that model. Exact numbers can grow, so
the space bound counts scalar slots and the operation bound excludes
bit complexity. Computing just the last variance once is linear either way.

| Insertions | Batch CEK transitions | Update and read CEK transitions |
|---:|---:|---:|
| 8 | 9,792 | 2,432 |
| 16 | 34,944 | 4,864 |
| 32 | 131,328 | 9,728 |
| 64 | 508,416 | 19,456 |
| 128 | 1,999,872 | 38,912 |

[The demo](domain-demo.ss) counts calls to the existing CEK machine's
`step` for all guest calls, including the readout. Both sides run in the
same interpreter. It excludes host setup, synthesis and serialization.
It also writes a closure capturing the generated update, query and
three numbers. [The fresh process](replay-domains.ss) loads just the
core and machine, restores the closure and forks it on inputs 4 and 8.

### What discovery guarantees

[The search](lisp/domains/discovery.ss) builds a linearly independent
basis of polynomial observations by exact elimination. For each row B
it requests the finite difference B(i + 1, x) − B(i, x), adding a slot
only for a nonzero remainder. It repeats until every row has an update.
Shifting preserves the finite-dimensional space of bounded-degree
polynomials. The search makes no claim of a globally smallest representation.

[The checker](lisp/domains/verify.ss) splits each emitted update into the
new item's contribution and a linear combination of the old slots.
It checks the former against B(0, a) and the latter against the binomial
expansion of B(i + 1, x). This verifies the update invariant for all
finite lists over exact rationals, starting from the zero tuple. The
translation from the original query to the readout is tested separately
against [the batch lowering](lisp/domains/batch.ss).

The aggregate front end accepts sequential scalar `let`, exact rational
literals, binary `+`, `-`, `*`, `square`, `(length xs)`, `sum` and `mean`.
The last two take `xs` or a single `map` or `map-indexed` over `xs`. The
lambda body is polynomial in its arguments and outer scalar bindings.
Means require a nonempty list. `summary-push` prepends, and `summarize`
uses a right fold to preserve order. Unsupported forms, effects inside
the query, inexact literals and unsupported updates are rejected.
Discovery has budgets of 12 for polynomial degree, 96 terms per checked
polynomial and 64 slots. The emitted programs use ordinary guest Lisp.

## Try the nine standard domains

```scheme
(map domain-name (current-domains))
(define inputs '((x int -4 4) (y int -4 4)))
(component (analyze '(+ (* 2 x) 1) inputs) 'congruence) ; (1 . 2)
(collapse-under '(if (< (+ x y) 5)
                     (if (< (+ (* 2 x) (* 2 y)) 10) x 99)
                     y)
                inputs)
; (let ((v1 (if (< (+ x y) 5) x y))) v1)

(collapse-under '(prefix? "tmp/" path)
                '((path text (cat "tmp/" (star (or "a" "b")))))) ; #t
(collapse-under '(even-list? (cons 2 (cons 1 xs)))
                '((xs states tree nil even)))                   ; #t
(collapse-under '(cyclic? p) '((p shape pair dag)))             ; #f
(collapse-under '(array-length a) '((a array 50)))             ; 50
```

Input contracts are promises by the caller. The resulting code assumes
them without inserting checks. Use `(x unknown)` for no information or
`(x value 3)` for a specific value. A concrete pair contract denotes that
particular object. Regular languages use whole strings, `any`, `cat`,
`or` and `star`. The first argument of `prefix?` is the desired prefix.
The scalar type checker supports text and arithmetic. Structural programs
run in the larger untyped Lisp. Use well-formed programs with defined
primitive applications, as the analysis describes successful return values.

| Component | Information retained |
|---|---|
| interval | Closed exact-integer bounds and branch narrowing |
| congruence | Residue and modulus, with zero modulus for singletons |
| symbolic | Equal exact expressions and distinct names for independent draws |
| polyhedra | Integer affine guards, checked by exact Fourier–Motzkin elimination over a rational relaxation |
| regular | String languages evaluated against prefix and equality automata |
| tree | Possible bottom-up states for nil, even or odd nonempty lists, improper pairs and atoms |
| shape | Pair identity, projections, shared nodes and cycles in immutable pair graphs |
| polynomial | Canonical sparse polynomials over exact values |
| collections | Array lengths, individual cells, key presence, values and sizes of persistent maps and sets |

See [the collection examples](CHALLENGES.md#what-can-the-abstract-interpreter-prove)
for a write through an unknown index and the facts that survive it.

The shape contracts are `(shape atom tree)` and `(shape pair topology)`
where topology is `tree`, `dag` or `cycle`. A DAG here has a repeated node
and no cycle. A cycle also counts as sharing. The tree automaton forgets
cyclic literals. The shape domain can still inspect them.

### Turn a proof on and off

```scheme
(define trick '(let ((x (if (< (random 2) 1) 0 4)))
                 (if (< x 3) (= x 0) #t)))
(define (knows? ds)
  (using-domains ds (lambda () (ai-known? (analyze trick)))))
(knows? (list interval-domain))                    ; #f
(knows? (list congruence-domain))                  ; #f
(knows? (list interval-domain congruence-domain))  ; #t

(parameterize ([on-proof (lambda (who op answer) (pretty-print (list who op answer)))])
  (collapse (core '(let ((x (random 6))) (= (+ (* 2 x) 1) 4)))))
```

Inside the true branch the interval narrows to [0, 2]. The only multiple
of four left is zero. This is the reduction between the two components.
Generic numeric inputs can be inexact or NaN, so the optimizer leaves
identities such as `x − x` alone without evidence of exactness.

## Extend the analyzer

[The engine](lisp/domains/engine.ss) represents a value as an association
list of components. An absent component means unknown. At the product
level `'bottom` means unreachable. Use `ai-known?` before `ai-constant`
because a proved false result is meaningful.

A domain supplies a name, transfer, join, widening and guard refinement.
`simple-domain` supplies conservative defaults for the last two. Transfers
receive an operation, argument products, operation-specific data and
the environment. Return a component, `#f` for unknown, or `(make-proof v)`
for an exact scalar result. A proof can remove code, so it must hold
for every possible input. Literal transfers return components only.

```scheme
(define sign-of-literal
  (simple-domain 'sign
    (lambda (op args data env)
      (and (eq? op 'literal) (exact-real? data)
           (cond [(negative? data) 'negative] [(positive? data) 'positive]
                 [else 'zero])))
    same-fact))
(using-domains (cons sign-of-literal standard-domains)
  (lambda () (component (analyze '(if (< (random 2) 1) 2 9)) 'sign)))
; positive
```

For structural domains, `tree-domain-for` takes a name, finite state set,
leaf classifier, binary transition and predicate lookup. For recursion
the engine iterates joined argument and answer facts, starts widening
after eight rounds and gives up at 24. A shared expression budget also
bounds untyped self-application. `on-iteration` observes these rounds.
A budget limit or an unproved property leaves less information available
to the specializer. `collapse/basic` remains available for comparisons.
