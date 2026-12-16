# How often does the compiler find the faster algorithm?

The compiler got 100 new, handwritten Scheme programs. It saw only one
source expression at a time, without names from the manifest, growth
targets, examples or expected answers.

| Run | Correct and within growth target | Also cheaper on the shared input |
|---|---:|---:|
| Compiler frozen before writing the new programs | 69 / 100 | 63 / 100 |
| [After studying the misses](challenges/after-100.scm) | 85 / 100 | 78 / 100 |
| With [first-hit analysis](REFLECTION.md) | 87 / 100 | 80 / 100 |

These are local exercises, not submissions to an external judge. The suite
was designed with this Scheme subset in mind and includes related problems.
Even the first score measures transfer within this collection. The later
scores measure progress on known programs. The [original 20](CHALLENGES.md)
and [next 40](REFLECTION.md) are scored separately. See [all 160 time bounds](COMPLEXITY.md).

## Try it

| Command | What you get |
|---|---|
| `make arena` | All scores and a fresh `out/arena.scm` |
| `make arena CHALLENGE=order` | All ten programs in one family |
| `make arena CHALLENGE=increasing-subsequence` | Source, derived equation, generated Lisp and measurements |
| `make arena CHALLENGE=zero-sum-slices` | A running sum compiled to a moving index |
| `make arena-first` | Replay the frozen compiler in a temporary copy and compare every result |
| `make stress` | Five larger tests with closed-form answers |
| `make test asm` | All benchmarks, regression checks and the existing compiler tests |

The [first run](challenges/first-pass.scm) and [tuned baseline](challenges/arena-baseline.scm)
record every exercise, including failures. The optional [historical replay](challenges/history/replay.sh)
uses `patch` and `sha256sum` to reconstruct and check the earlier compiler
and verify the fixed corpus. It leaves the working compiler alone.

## Where did the gains come from?

| Family and source | First | Tuned | Also cheaper | Examples |
|---|---:|---:|---:|---|
| [Choices and jumps](challenges/arena/decisions.scm) | 4 | 10 | 9 | Decode digits, frog energy, stone game |
| [Repeated scans](challenges/arena/scans.scm) | 7 | 10 | 9 | Arithmetic slices, single trade |
| [Two sequences](challenges/arena/grids.scm) | 9 | 9 | 7 | Wildcards, time warping, alignment |
| [Trees](challenges/arena/trees.scm) | 9 | 9 | 9 | Tilt, deepest leaves, uniform subtrees |
| [Query batches](challenges/arena/queries.scm) | 8 | 9 | 9 | Rank, latest reading, ledger resets |
| [Pairs](challenges/arena/pairs.scm) | 9 | 9 | 7 | Distinct count, duplicates, gap detection |
| [Ordered keys](challenges/arena/order.scm) | 8 | 9 | 9 | Increasing subsequences, reverse pairs |
| [Sums and budgets](challenges/arena/sums.scm) | 7 | 9 | 8 | Exact change, partition gap, knapsack |
| [Finite states](challenges/arena/states.scm) | 8 | 10 | 10 | Stock cooldown, paint houses, flip costs |
| [Other challenges](challenges/arena/beyond.scm) | 0 | 3 | 3 | Three Sum, zero-sum slices, histograms |

## What the compiler learned

The biggest surprise was that an optimization written for range counts
also compiled an exponential longest increasing subsequence search.
The inputs are positive numbers, so zero is a valid initial lower bound.

```scheme
(define src
  (list-ref (assq 'increasing-subsequence (read-one "challenges/arena/order.scm")) 4))
(pretty-print src)
(define p (discover src))
(pretty-print (plan-report p))
(pretty-print (plan-program p))
(guest-result (guest-call (plan-program p) '(10 9 2 5 3 7 101 18))) ; 4
```

Assume the tail has already been processed. Let F(k) be the best length
using values strictly above k. For a new head x the program can skip x,
or take x when k < x. Taking x earns **1 + F(x)** regardless of k.
Store that score at key x and take the maximum over keys above k. Repeated
keys keep the larger score. Strict comparisons prevent reusing equal values.

This [analysis](lisp/structural/threshold.ss) reads the comparison, the
combining operator and the contribution from the source. A sum of unit
weights below a key counts inversions. A maximum above a key gives the
subsequence program. The generated code uses [persistent AVL trees](lisp/structural/avl.ss)
with cached sums and maxima. For n entries and d distinct keys this
takes O(n log(d + 1)) node work. On the increasing 12-element comparison
the original consumed 446,391 work units and the generated code used 1,690.

Other rules address different sources of repeated work.

- **Reachable arguments.** [Translated recursion](lisp/structural/translations.ss)
  becomes a union of shifted sets, a sum of multiplicities, or a min/max
  over terminal scores. Sparse support can still grow exponentially.
  Only nonnegative integral translations with a suitable target can use
  the truncated bitmap. Keeping one bit per reachable value would lose
  multiplicities in the counting tasks.
- **Bounded budgets.** The analysis checks that every decrement is
  guarded. When input costs are natural numbers, a row for budgets
  0 through B suffices. The guest fills n(B+1) cells using persistent
  arrays. B is fixed in the benchmark. Signed or fractional costs run
  the original recursion. The current initial budget limit is 4,095.
- **Moving keys.** A helper may shift the query argument by d on every
  recursive call. Store its answer at key k + offset. Prepending an
  element adds d to the offset and updates one exceptional key. This
  yields a one-pass count of zero-sum slices.
- **Nested searches.** [Set discovery](lisp/structural/membership.ss)
  can leave an invariant target in an inner scan. Three Sum keeps the
  outer search and builds a suffix set for the two remaining positions.
- **Compound guards.** The [list analysis](lisp/domains/recursive-source.ss)
  joins minimum lengths across paths, splits a dynamic choice between
  constant modes and checks when a helper only receives nonempty inputs.
  This alone recovered eleven cases.

## Reading the metric

The [driver](challenges/arena.ss) first compares the original guest
program on small and shared inputs with a separate [memoizing evaluator](challenges/oracle.ss).
That evaluator shares syntax lowering and evaluates the recursive bodies
directly. It supplies the larger answers without running exponential
searches in full. Only the original and generated guest executions are
metered. Wrong answers fail the run. Unsupported programs stay in the
denominator. A plan that grows acceptably can still lose on its comparison
input. Wildcard matching short-circuited in 1,104 units while the full
grid took 11,542.

Each supported plan is measured at 32, 64 and 128 on two deterministic
[input families](challenges/inputs.ss). Every doubling must stay under
2.3× for a linear target, 2.7× for n log n, or 4.6× for quadratic.
These finite checks cannot distinguish nearby asymptotic classes or
establish worst-case bounds. The smaller shared size varies by problem
to keep naive execution practical. The recorded row format is
`(name group result target shared-n original generated plan sweep-0 sweep-1)`.

Work is CEK transitions plus instrumented collection operations, including
index construction, path copying, bucket comparisons, AVL work and bitmap
words. The [meter](challenges/common.ss) excludes compilation, generating
inputs, the oracle, garbage collection and the general bit cost of exact
arithmetic. Ratios compare work units, not elapsed time.

The [stress run](challenges/stress.ss) checks 4,096 ascending items for
the subsequence rule, 8,386,560 inversions on 4,096 descending items,
8,390,656 zero-sum slices of 4,096 zeros, and an impossible odd target
on 10,000 even items. Three Sum can stop early in the scored sweeps,
so an extra all-positive family forces a full search. Its costs at 64,
128 and 256 items are 479,206, 1,920,686 and 7,690,304.

Thirteen exercises in this batch remain unsupported. The [new stack pass](REFLECTION.md)
recovered daily temperatures and next-greater sum. Histogram area and
trapped rain still require different reasoning about boundaries.
