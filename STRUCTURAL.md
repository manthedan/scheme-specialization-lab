# Let the recursive calls choose the state

Run **`make structural`** to compare the naive and generated Lisp,
print the discovered dependencies, edit a persistent tree, build a
query index and restart a saved row in a fresh interpreter. The demo
also writes the generated Chez function to `out/generated-grid.scm`.
Use **`make explore`** for the examples here.

## A two-argument function

[The input](examples/edit-distance.scm) runs in Chez as ordinary Scheme.

```scheme
(define (distance xs ys)
  (cond ((null? xs) (length ys))
        ((null? ys) (length xs))
        ((= (car xs) (car ys))
         (distance (cdr xs) (cdr ys)))
        (else
         (+ 1 (min (distance (cdr xs) ys)
                   (distance xs (cdr ys))
                   (distance (cdr xs) (cdr ys)))))))
```

Read the same file as data. No annotations or example answers are needed.

```scheme
(define p (discover (read-one "examples/edit-distance.scm")))
(pretty-print (plan-report p))
(define fast (compile-grid p))
(fast (text-vector "kitten") (text-vector "sitting")) ; 3
(pretty-print (grid-scheme p))
```

The [constructor interpreter](lisp/structural/source.ss) executes the
definition symbolically for all four pairs of empty and nonempty lists.
It follows lexical bindings and branches. When a recursive call occurs,
[the suffix analysis](lisp/structural/grid.ss) records how many tails
have been taken from each original argument. The pair of counters is a
name for a subproblem.

For example, take the tail of the first argument, then the second.
Reversing those two operations reaches the same pair. A call taking both
tails at once reaches it too. These equalities hold for any input values
where the paths are taken. Summing offsets finds potential overlaps even
when the source uses different names for the intermediate tails.

The compiler extracted this expression for a nonempty pair. The `read`
arguments are **relative offsets from the current suffixes**.

```scheme
; (if (= x y)
;     (read 1 1)
;     (+ 1 (min (read 1 0) (min (read 0 1) (read 1 1)))))
```

Every edge strictly decreases the sum of remaining lengths. Computing
in increasing suffix length puts each input before its consumer. The
compiler substitutes a storage location for each read.

| Dependency | Value while scanning a row |
|---|---|
| (1, 0) | Old value in the current column |
| (0, 1) | Already updated preceding column |
| (1, 1) | Old preceding column, saved before the overwrite |

The generated Chez code chooses the shorter input for columns and
transposes the *expressions* too. This matters with asymmetric costs.
It uses one mutable vector of min(m,n) + 1 entries and a constant number
of scalars. The extra diagonal register is omitted when unnecessary.
The generated guest Lisp uses immutable list rows and a right fold. It
keeps a linear continuation stack. The host function accepts vectors,
the guest takes lists, and `text-vector` converts a string to character
codes. No Unicode normalization or grapheme segmentation is performed.

When the only dependency is `(1, 1)`, both backends follow a single
diagonal. The [mismatch counter](challenges/mismatches.scm) benefits from
this rule. See the [challenge results](CHALLENGES.md) for the work saved
and for a separate transformation that turns nested searches into sets.

### When one path is enough

Two programs can have **exactly the same recursive offsets** and need
different schedules. The [merge example](test-demand.ss) can take a
step right, down or diagonally. It chooses one with nested conditionals.
Edit distance can take the same three steps, but its `min` needs the
answers to all three on a mismatch.

The [demand analysis](lisp/structural/demand.ss) computes an upper bound
on the number of recursive reads forced by one evaluation of a symbolic
cell. It runs after the constructor analysis, on normalized equations.
It has no access to the task name, difficulty, input values or scores.

| Expression | Upper bound D |
| --- | --- |
| Scalar or local observation | 0 |
| `(read dx dy)` | 1 |
| Strict operator | Sum of the bounds on its arguments |
| `(if test yes no)` | D(test) + max(D(yes), D(no)) |

Counting the test catches short-circuit search. For example,
`(or (f …) (f …))` can demand both answers when the first is false.
We also count repeated reads of the same offset separately. Naively
emitting two copies of a recursive call could double the work at every
step. The existing diagonal loop already shares such reads.

The plan report gives bounds for empty/empty, empty/pair, pair/empty
and pair/pair, in order. Whenever all four are at most one, each
evaluation can create at most one child. The existing decrease check
requires every child to shorten the combined remaining length by at
least one. Together those facts bound a run by **m + n + 1 cells**.
For the merge example the bounds are `(0 1 1 1)`. For edit distance
they are `(0 0 0 3)`, so the rolling row stays.

The guest loop holds one suffix fixed while advancing the other, so
it can reuse the fixed list's emptiness test. When equations observe a
length it counts that list once and maintains a counter. The native
loop walks two vector indices. Neither allocates a table. Non-tail calls
can still use linear continuation space. The bound is conservative and
can overestimate demand when several tests are correlated.

Run `make demand-test` for the guest and native checks, or
`make tiers CHALLENGE=is-subsequence` to see the equations and code
behind the [measured regression and fix](TIERS.md#when-the-table-hurts).

### What was built into the compiler?

The compiler knows suffixes, a well-founded order, scalar operations
and a generic schedule for two arguments. The source supplies the base
cases, guards, scores and recursive edges. There is no name lookup for
a particular algorithm. Try a different program through exactly the
same entry point.

```scheme
(define q (discover (read-one "examples/common-subsequence.scm")))
(define r (discover (read-one "examples/lattice-paths.scm")))
((compile-grid q) (text-vector "kitten") (text-vector "sitting")) ; 4
((compile-grid r) (text-vector "kitten") (text-vector "sitting")) ; 1716
(pretty-print (plan-report r))  ; two dependencies, no diagonal
```

The [tests](test-structural.ss) also change the operation costs, use
different costs in the two directions and replace length-based boundaries
with recursive calls on the axes. The checker `verified-grid?` reconstructs
the equations and checks that the Lisp program is closed. It is a
consistency check. End-to-end correctness of the lowering is tested
against separate executions of the original functions.

### Is this genuinely less work?

For disjoint lists of length n the original performs three recursive
calls per interior cell visit. The call tree grows exponentially.
The generated code computes each interior cell once. For inputs of
lengths m and n it performs Θ((m + 1)(n + 1)) cell evaluations in the
unit-cost model. Full tabulation can lose on small inputs or when a
guard would have pruned most of the recursion, such as equal strings.

| n | Original comparisons | Generated comparisons | Original CEK steps | Generated CEK steps |
|---:|---:|---:|---:|---:|
| 2 | 6 | 4 | 1,483 | 1,610 |
| 4 | 160 | 16 | 39,681 | 4,534 |
| 6 | 4,494 | 36 | 1,135,459 | 8,970 |
| 7 | 24,319 | 49 | 6,182,832 | 11,755 |

[The demo](structural-demo.ss) runs both functions on the same CEK,
including the original length scans. Comparisons count completed guest
`=` operations. Counts exclude analysis, compilation and host preparation.

### Keep the row and discard the first list

```scheme
(define (codes s) (vector->list (text-vector s)))
(define target (codes "sitting"))
(define previous
  (fold-right (lambda (x row) (grid-push p target x row))
              (grid-seed p target) (codes "itten")))
(map (lambda (ch) (grid-answer (grid-push p target (char->integer ch) previous)))
     (string->list "ks")) ; (3 2)
```

Use the same plan and target for all updates of a saved row. Its first
field is the length already consumed. The rest are answers for each
suffix of the fixed target, starting with the whole target. One prepend
takes linear work in the target length. [The replay](replay-structural.ss)
restores the generated closure with only the core and machine loaded.

## Tree queries after an edit

[Diameter](examples/tree-diameter.scm) calls height on subtrees at every
branch. [The tree pass](lisp/structural/trees.ss) starts from the requested
answer, then adds every helper result it needs from a child. A helper on
the current node can be inlined. A helper on a child becomes a slot.

```scheme
(define d (discover (read-one "examples/tree-diameter.scm")))
(tree-slots d) ; (diameter height)
(define original (tree-build d '((1 . 2) . (3 . 4))))
(define edited (tree-update original '(right left) '(5 . 6)))
(list (tree-answer original) (tree-answer edited)) ; (4 5)
(eq? (vector-ref (tree-root original) 2)
     (vector-ref (tree-root edited) 2)) ; #t
```

The generated fold visits a tree once. The materialized version caches
the tuple at each node and shares repeated input pairs. Edits rebuild
the replacement and its ancestor path only. The original view survives.
In the demo a balanced tree has 2,047 nodes. Replacing one leaf by a pair
of leaves builds 3 replacement nodes and 10 ancestors. For a fixed query,
the cost is proportional to the replacement size plus path length.
A path can be linear in a skewed tree.

The very same equations can participate in abstract interpretation on
numeric leaves and `cons` constructions.

```scheme
(using-domains (cons (tree-summary-domain 'metrics d) standard-domains)
  (lambda ()
    (map ai-constant
         (component (analyze '(cons (random 6) (cons 1 (random 6)))) 'metrics))))
; (3 2)
```

[Maximum subtree sum](examples/subtree-sum.scm) discovers a different
pair of observations, the best subtree sum and the sum of the whole tree.

## Choosing an index

[The index pass](lisp/structural/index.ss) observes the query as a
function of an unknown key. One prepend may change every answer by a
uniform amount, with a different update at a single exceptional key.
The pass splits on that equality and checks the symbolic update off
the exceptional point. Three storage choices follow.

| Discovered update | Representation |
|---|---|
| Only a uniform translation | One scalar |
| Other keys unchanged | Point map with the empty answer as default |
| Other keys all shift by the same amount | Global offset plus a map of deviations |

For [spending outside a category](examples/except.scm), the total for
all exclusions goes up by the new amount except for the category just
added. Maintain that global offset and fix one entry. The lookup is
offset plus its deviation. Missing keys have deviation zero.

```scheme
(define ix (discover (read-one "examples/except.scm")))
(pretty-print (plan-report ix))
(define saved (index-build ix '((1 . 3) (2 . 4) (1 . 2))))
(define later (index-push saved '(1 . 10)))
(map (lambda (k) (index-query saved k)) '(1 2 3)) ; (4 5 9)
(map (lambda (k) (index-query later k)) '(1 2 3)) ; (4 15 19)
```

The compiler derives the key expression and the update rule. The
[persistent AVL implementation](lisp/structural/avl.ss) is supplied by
the runtime. Its depth is logarithmic in the number of distinct keys k.
After a build costing O(n log(k + 1)), each lookup or prepend costs
O(log(k + 1)) for nonempty maps. Small or one-off queries may be cheaper
to scan. The demo counts key tests and tree nodes visited separately.

## Scope

* Use pure numeric functions over exact rationals. Lists are finite and
  proper. Trees have numeric leaves and binary pairs, with cycles rejected.
  Indexed inputs are numbers or dotted pairs of exact numbers.
* The grid accepts one binary definition. Calls must preserve argument
  origins, take at most one tail per axis, and advance at least one axis.
  Branches must guard projections. Unrestricted recursion, crossed
  arguments, lookahead of multiple cells and dynamic accumulators fall
  outside this pass.
* Tree functions are unary. They can recurse on direct children and call
  earlier helpers. An indexed recursion must pass the query key unchanged
  down the tail. The current pass handles a single exceptional equality
  with a query-independent default and a uniform additive change elsewhere.
* `discover` tries an unchanged scalar parameter before two list arguments.
  With unary functions it tries the earlier list compiler first. Use
  `discover-grid`, `discover-tree` or `discover-index` to specify an
  interpretation explicitly when data shapes are ambiguous.
