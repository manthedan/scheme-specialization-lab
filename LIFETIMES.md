# What could still observe this value?

[Run report](reports/lifetime/REPORT.md) · [Generated Scheme and evidence](reports/lifetime/plans.scm) · [All 220 scores](challenges/tiers/SCORES.md)

Consider editing **0 0 1** into **0 1 0**. One swap does it. A compiler
that forgets the previous row of the edit table too soon returns **2**.
The [checker](lifetime/check.ss) found this example by deliberately
redirecting an old read to a newer row.

Now consider the maximum of every window. When a larger value arrives,
a smaller value can become irrelevant before its window expires. For
some computations a value never expires, yet its identity can still be
forgotten. All three cases start with the same question. **Which future
observations can still tell the difference?**

The experiment gets a partial unification. A shared analysis derives
future uses. Five code generators exploit different properties of those
uses. One of them handles histogram area, the sum of slice minima and
moving maxima with the same recursive traversal. It never constructs
the collection of active starts used in the [earlier experiment](WINDOWS.md).

## What the compiler receives

A [separate process](lifetime/isolated.ss) loads the guest machine,
ordinary Scheme front ends, exact polynomial and order operations, and
the [new compiler](lisp/derived/lifetime/compiler.ss). It checks that the
previous grid, stack, deque and frontier optimizers, lesson library and
benchmark evaluator are absent. [Search](lifetime/search.ss) gets the
220 Scheme terms with identifiers intact. The exercise names, tiers,
input distributions, expected results and cost targets stay outside it.
The new pass makes no model calls.

We supplied the recurrence fragments it can recognize, rules for
inverting array and suffix reads, a finite order language, and backends
for traversing nested intervals, keeping rows, differencing sums,
aggregating moments and fusing returns. In particular the compiler can
use the fact that a contiguous slice contains every position between
its endpoints. The analysis derives when a value stops mattering within
those assumptions. It does not invent a general compiler from examples.

## From a read to its last use

A read at step `t` of a result produced at `t − d` means that a new
result might be read at age `d`. Collect the ages from the equations.
Represent a finite or eventually repeating read pattern by a machine
that advances one state when its input ages by a step. A state either
permits a read now or does not.

The [common solver](lisp/derived/lifetime/demand.ss) starts with no live
states. Repeatedly add a state if its successor permits a read or already
belongs to the live set. The least fixed point tells us what must survive
**after** the present step. For a symbolic countdown of width `k`, the
compiler uses the closed form `age + 1 < k`. For an unbounded reduction,
a second analysis can establish a value-dependent end to its lifetime.

The solver also partitions states. Start by distinguishing read from
no-read, then split states whose successors are distinguishable. States
left together agree on every future read decision, including the present
one. Numeric observations still need a separate algebraic justification
before their values can be merged.

### A gap is different from death

The [grid front end](lisp/derived/lifetime/grid.ss) unfolds the recursive
equation under increasingly precise list-length cases. It records the
offsets of recursive calls, then uses the live ages to choose the carried
rows. The generated code uses ordinary guest lists.

| Source | Row offsets read | Completed row ages retained |
| --- | --- | --- |
| [Edit distance](examples/edit-distance.scm) | 0, 1 | 0 |
| [Adjacent swaps](challenges/tiers/hard.scm#L124) | 0, 1, 2 | 0, 1 |
| [A recurrence with a gap](lifetime/examples.scm#L2) | 0, 3 | 0, 1, 2 |

In the last example a row goes unread for two steps. Discarding it
during that silence breaks the third step. These are sufficient bounds
for this row schedule. They can overestimate demand on individual inputs.
A separate check counts strict calls and takes the maximum across the
arms of a conditional. The pass declines tables when each evaluation
can follow at most one recursive edge.

## One traversal for three problems

Take an input position `i`. Which slices would change their extremum if
we erased its value? Ties need a consistent rule so each slice contributes
exactly once. The [order search](lisp/derived/lifetime/order.ss) tries all
64 pairs of predicates on the comparisons `<`, `=` and `>` between an
earlier value and a later value. One predicate says the earlier position
wins. The other says the later position wins.

For each pair the solver requires exactly one winner. The winner must
give the same reduction as both values in every surrounding context.
The pairwise choices must also be transitive. Three ranks cover every
weak ordering of three values in this comparison-only language. Two
solutions survive for a maximum, one assigning equal values to the first
occurrence and the other assigning them to the last. Both are executed.

Let `L` and `R` be the nearest positions to the left and right that beat
`i` under the selected policy. At the boundaries use −1 and the input
length. Position `i` owns exactly the slices with

```text
L < start ≤ i ≤ end < R
```

For example, in **9 7 2 5 4**, the **7** has index 1, left boundary 0
and right boundary 5. It owns the four slices starting at index 1 and
ending at indices 1 through 4. Only one has width three. This is how a
whole collection of starts disappears from the implementation.

| Observation | How the generated code settles one position |
| --- | --- |
| Sum of slice minima | Multiply the minimum by `(i − L)(R − i)`. |
| Histogram area | Evaluate the affine reward at the shortest and longest owned lengths and retain the maximum, including the source's zero seed and height cap. |
| Moving maximum or minimum | Intersect the slice bounds with `end = start + k − 1`. Emit the winning value once for each legal start. |

The ordering proof implies the replacement lifetimes are nested or
disjoint. If an earlier position beats a later one, anything that
defeats the earlier position must also defeat the later one. A recursive
call can therefore return at its first defeat and hand the unconsumed
suffix back to its caller. Each position opens and closes one call.
For list output, guest closures compose the emitted chunks in input order.
[Inspect the generated maximum](reports/lifetime/plans.scm#L2139).

The runtime-width maximum does Θ(n) logical work including output for
valid widths. It can defer O(n) work in continuations and closures. The
[earlier deque](reports/windows/REPORT.md) uses k array slots and supports
incremental eviction. The new traversal consumes the input before
returning the result list. At 1,024 increasing items and width 513 it
took 350,774 guest work units, compared with 568,752 for the deque and
14,532,244 for the naive recursion. The [sweep](reports/lifetime/REPORT.md)
includes the loss at 16 items and additional input shapes. The extra
width experiments stay outside the 220.

## What if the value never dies?

The [even-length slice program](challenges/tiers/medium.scm#L30) sums
the square of each qualifying slice sum. Any earlier prefix total might
still be needed. The scalar control toggles, so two ages can share a
class only when their future read patterns agree.

Write `p` for a prefix total before a slice and `s` for the current total.
Expanding the square gives

```text
Σ (s − p)² = count · s² − 2s · Σp + Σp²
```

The [moment generator](lisp/derived/lifetime/moments.ss) follows literal
control transitions until one repeats, runs the partition refinement,
expands the observed polynomial and emits storage for the required powers.
Here it derives three scalars for each of two classes. The same code
derives twelve for a [cube observed every third step](lifetime/examples.scm)
and two when a changing flag has no visible effect. The calculations
use exact numbers. The cost model excludes integer bit complexity.

Two simpler uses of the same analysis round out the experiment.

* For a bounded additive fold the [difference generator](lisp/derived/lifetime/difference.ss)
  updates the sum at its two read boundaries. It supports the half-length
  maximum over sums and a separate runtime-width list of sums.
* For [fair cuts](challenges/tiers/medium.scm#L8) a prefix maximum travels
  down the recursive calls and a suffix minimum travels back. The
  [fusion pass](lisp/derived/lifetime/fusion.ss) finds that each suffix
  result can be consumed and passed to the parent in the same return.
  This removes repeated suffix scans.

## How far did the unification go?

The isolated pass produced **30 plans out of 220**. All passed the
answer and growth checks, and 28 also saved work. The two losses were
the fixed width-three maximum and wildcard matching. The analysis
declined 190 programs, including the shortest signed slice, which the
earlier deque experiment handles. Its hit condition depends on a changing
prefix sum, outside the new interval ownership proof.

The integrated compiler keeps existing base plans first. Then it tries
lifetimes before the saved lessons. This policy preserves the old
width-three register plan and the shorter-axis grid implementation.
The new grid uses the source's axis order. Four former lesson wins
became cheaper, three declines became wins, and all other rows stayed
unchanged. The [next experiment](REFINEMENT.md) takes the 14 declines
in this [snapshot](challenges/tiers/before-refinement.scm) and searches
for reusable recursive calls. [Compare all runs](reports/tiers/REPORT.md).

The sources were visible during development. The current limits include
three levels of grid lookahead, twelve reachable scalar control states
and degree six for the polynomial observations. The symbolic arguments
apply to pure, well-defined inputs in the supported fragments. The
implementation has differential tests and reproducible evidence, with
no end-to-end machine-checked correctness proof.

## Reproduce it

```sh
make lifetime-test
make tiers CHALLENGE=transpose-edit
make tiers-test
make reports
```

The [shared harness](challenges/tiers/measure.ss) checks the same
samples, growth sweeps and costs in both runs. The [extra tests](lifetime/check.ss)
also compare both tie policies with the original program and a separate
evaluator, audit finite read machines, mutate saved plans and search for
counterexamples to premature row reuse. Plans are ordinary data. To compare the new pass with default discovery
in a fresh Chez session, try the following from the repository root.

```scheme
(load "experiments.ss")
(define source (caddr (read-one "windows/examples.scm")))
(define plan (discover-lifetime source))
(pretty-print (plan-report plan))
(guest-result (guest-call (plan-program plan) '(9 7 2 5 4) 3))
(guest-result (guest-call (plan-program (discover source)) '(9 7 2 5 4) 3))
```

Both programs return `(9 7 5)`. The first uses nested lifetimes and
the second uses the earlier indexed layout.
