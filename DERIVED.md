# What can a recursive call forget?

[All 220 scores](challenges/tiers/SCORES.md) · [Scoring rules](TIERS.md) ·
[157-win run](challenges/tiers/before-derived.scm) · [183-win run](challenges/tiers/before-dominance.scm)

This report preserves the measurements from the **183-win run**.
The [later dominance experiment](DOMINANCE.md) replaced the two
handwritten stack schedules. [Compare the current results](reports/tiers/REPORT.md).

A naive program counts distinct subsequences by finding the next copy of
a symbol, skipping over it, and recursively counting again. What does
the caller actually need from that search? **Just the count after the
next occurrence.** Walking backwards, we already computed it.

That observation took [distinct-words](challenges/tiers/hard.scm#L34)
from **745,738 to 5,835** guest work units at length 18. The generated
program used 10,343, 20,647 and 41,255 units at lengths 32, 64 and 128
on the structured stream. The same analysis can save a position instead
of a count when the caller asks for distance.

## What changed

We studied the 49 declines in the 157-win run and implemented seven
families of analyses. The [dispatcher](lisp/structural/discover.ss) tries
them after the existing base compiler declines, before the four saved
lessons. The input to discovery is the Scheme program alone. The analyses
have no access to challenge names, test inputs, target complexity or costs.
There is no model call or training during compilation or evaluation.

| Analysis | Information kept | New plans | New wins |
| --- | --- | ---: | ---: |
| [Indexed views](lisp/derived/views.ss) | A function of a query key, stored as point updates or ordered coefficient sums | 10 | 9 |
| [Finite control](lisp/derived/modes.ss) | A tuple of reachable calls at a tree node or suffix pair | 5 | 5 |
| [List builders](lisp/derived/lists.ss) | A pending affine map and an output tail | 3 | 3 |
| [Prefix differences](lisp/derived/segments.ss) | Positions grouped by prefix value | 3 | 3 |
| [Monotone stacks](challenges/history/extrema.ss) | Blocks of starts with the same running minimum or maximum | 2 | 2 |
| [Checkpoints](lisp/derived/checkpoints.ss) | One observation per next matching key | 2 | 2 |
| [Bounded support](lisp/derived/support.ss) | A growing interval or a small product of remaining budgets | 2 | 2 |
| **Total** | | **27** | **26** |

The base compiler went from 145 to **171** wins. With the same lessons
it went from 157 to **183**. The [comparison test](challenges/tiers/test.ss)
checks that every new plan was previously declined and that the other
193 rows stayed identical, including all previous generated costs.
These are development results on visible problems. Measuring transfer
requires a fresh set after freezing the compiler.

## One nested loop, two data structures

The [slice analysis](lisp/derived/scans.ss) unfolds the inner and outer
scans once. It checks that they use the same reducer, that each start
launches an independent scan, and that the inner state advances one
item at a time. The update equation determines the representation.

### Addition gives a prefix index

If each step adds a local increment, the state for the slice from
position `i` up to but excluding `j` is `seed + P[j] − P[i]`, where
`P` is the prefix sum. At each endpoint the compiler asks which earlier
prefixes could satisfy the guard. The result determines what to store.

* To maximize length, keep the earliest start for each prefix.
* To sum lengths, keep a count and the sum of the starting positions.
* To count slices in a closed band, subtract the counts strictly below
  and strictly above it from the total number of starts.

### Minimum or maximum gives a stack

Suppose the state is the smallest value seen since a start. When a new
low arrives, a whole group of starts now have the same minimum and will
evolve together. The compiler can merge them after accounting for their
contributions so far. For example, on `[3, 1, 2]` the first two starts
both have minimum 1 after the second item. Appending 2 leaves that
group intact and creates a new group with minimum 2.

The stack records a height, a leftmost start `L` and the endpoint `B`
where that group formed. When the group closes just before endpoint
`j`, it represents all starts from `L` through `B` and all inclusive
endpoints from `B` through `j − 1`. The compiler charges this rectangle
of slices once.

* For the sum of slice minima, the contribution is
  `height × (B − L + 1) × (j − B)`.
* For histogram area, the widest represented slice has width `j − L`.
  The generated code considers both extreme widths, which also works
  for affine rewards with negative slopes.

Each item causes one push and one eventual pop. Both examples go from
quadratic enumeration to linear stack work. The analysis accepts
running maxima as well. For sums of affine rewards it evaluates the
reward at the mean width and multiplies by the slice count. A quadratic
function of width falls outside the rule.

The stress test gives the stack three very different lifetimes.
Increasing inputs postpone all pops until the end. Decreasing inputs
force a pop at every step. Constant inputs exercise ties. For each
program all nine answers matched closed-form results.

| Program and input | n = 1,024 | n = 2,048 | n = 4,096 |
| --- | ---: | ---: | ---: |
| Sum of minima, increasing | 363,575 | 727,095 | 1,454,135 |
| Sum of minima, decreasing or constant | 359,483 | 718,907 | 1,437,755 |
| Histogram, increasing | 373,815 | 747,575 | 1,495,095 |
| Histogram, decreasing or constant | 379,953 | 759,857 | 1,519,665 |

## Other representations

* **Finite control.** Start at the actual entry call and symbolically
  unfold each constructor. Intern each recursive call by function and
  literal control arguments. For tree cameras the result is an entry
  slot and four combinations of two flags. The generated fold visits
  each child once. For affine-gap alignment the same exploration finds
  three gap modes and the entry, then schedules their equations over
  suffix pairs with a rolling row. Discovery stops at 16 slots or when
  its expansion budget runs out.
* **List builders.** When a helper maps each element to `a × z + b`
  and appends a fixed suffix, compose the maps and accumulate the
  pending tail. Reversal, moving zeros and running balances all cease
  rescanning previously produced output.
* **Indexed views.** A contribution `a(x) × k + b(x)` restricted to a
  half-line of keys can be answered with ordered sums of its coefficients.
  Other cases track a common offset with sparse exceptions, a histogram
  over an invariant input, or an update that looks one record ahead.
  For a guarded minimum, switching from cost to savings relative to
  skipping everything turns the lookup into a range maximum.
* **Bounded support.** One analysis checks a point seed and zero-preserving
  shifts by at most one. After consuming `n` items the answer outside
  indices 0 through `n` is zero. Another checks two to four independent
  budgets, with at most 32 joint cells. If any runtime decrement is
  negative or fractional, the emitted code uses the original recursion.
  That fallback can still be exponential.

## Every changed program

The ratio divides original work by generated work at the same input
size. Work includes guest-machine transitions and collection charges.
It excludes compilation, elapsed time and the bit cost of arithmetic.
A win also requires passing the [growth checks](TIERS.md#how-scoring-works).

| Program | Tier | Plan | n | Original | Generated | Ratio | Result |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| [running-balances](challenges/tiers/easy.scm#L2) | Easy | list-builder | 48 | 60,482 | 4,399 | 13.7× | win |
| [backwards](challenges/tiers/easy.scm#L8) | Easy | list-builder | 48 | 48,914 | 2,234 | 21.9× | win |
| [push-zeros](challenges/tiers/easy.scm#L13) | Easy | list-builder | 48 | 43,898 | 2,858 | 15.4× | win |
| [keep-last](challenges/tiers/easy.scm#L36) | Easy | indexed-view | 48 | 53,018 | 12,655 | 4.2× | win |
| [first-singleton](challenges/tiers/easy.scm#L42) | Easy | indexed-view | 48 | 127,481 | 15,193 | 8.4× | growth-miss |
| [longest-balanced-bits](challenges/tiers/medium.scm#L23) | Medium | endpoints | 48 | 116,690 | 9,807 | 11.9× | win |
| [closest-repeat](challenges/tiers/medium.scm#L37) | Medium | checkpoints | 48 | 69,774 | 14,881 | 4.7× | win |
| [overtake-bill](challenges/tiers/medium.scm#L66) | Medium | indexed-view | 48 | 63,866 | 16,779 | 3.8× | win |
| [hiring-threshold](challenges/tiers/medium.scm#L72) | Medium | indexed-view | 64 | 307,364 | 18,495 | 16.6× | win |
| [matching-runs](challenges/tiers/medium.scm#L77) | Medium | indexed-view | 64 | 264,517 | 23,440 | 11.3× | win |
| [alternating-colors](challenges/tiers/medium.scm#L101) | Medium | indexed-view | 12 | 77,452 | 4,552 | 17.0× | win |
| [distinct-words](challenges/tiers/hard.scm#L34) | Hard | checkpoints | 18 | 745,738 | 5,835 | 127.8× | win |
| [bracket-completions](challenges/tiers/hard.scm#L42) | Hard | support-strip | 14 | 587,092 | 17,819 | 32.9× | win |
| [tree-cameras](challenges/tiers/hard.scm#L60) | Hard | tree-modes | 10 | 408,771 | 5,482 | 74.6× | win |
| [fork-matching](challenges/tiers/hard.scm#L72) | Hard | tree-modes | 10 | 56,867 | 5,157 | 11.0× | win |
| [slice-minima](challenges/tiers/hard.scm#L83) | Hard | extrema-blocks | 48 | 68,522 | 17,095 | 4.0× | win |
| [slice-band](challenges/tiers/hard.scm#L96) | Hard | endpoints | 48 | 105,866 | 12,647 | 8.4× | win |
| [right-ranks](challenges/tiers/hard.scm#L103) | Hard | indexed-view | 48 | 63,866 | 9,392 | 6.8× | win |
| [affine-gaps](challenges/tiers/hard.scm#L132) | Hard | grid-modes | 6 | 1,602,113 | 23,231 | 69.0× | win |
| [common-block](challenges/arena/grids.scm#L43) | Medium | grid-modes | 7 | 473,515 | 10,447 | 45.3× | win |
| [min-removals](challenges/arena/order.scm#L43) | Medium | indexed-view | 11 | 204,736 | 5,533 | 37.0× | win |
| [target-cardinality](challenges/arena/sums.scm#L60) | Hard | support-box | 10 | 115,833 | 17,160 | 6.8× | win |
| [histogram](challenges/arena/beyond.scm#L9) | Hard | extrema-blocks | 48 | 109,634 | 17,575 | 6.2× | win |
| [majority-vote](challenges/arena/beyond.scm#L31) | Easy | indexed-view | 48 | 197,753 | 17,400 | 11.4× | win |
| [exact-segments](challenges/arena/combinations.scm#L27) | Hard | endpoints | 48 | 102,578 | 20,556 | 5.0× | win |
| [reward-below](challenges/arena/combinations.scm#L58) | Medium | indexed-view | 48 | 154,452 | 10,467 | 14.8× | win |
| [longest-zigzag](challenges/arena/open.scm#L28) | Medium | tree-modes | 48 | 10,644 | 8,798 | 1.2× | win |

### Why first-singleton still misses

The compiler builds a histogram once, then probes it until the first
unique item. At the shared size it used **15,193** units against **127,481**.
On structured inputs the generated costs were 10,145, 20,239 and 40,427.
On mixed inputs the first unique item came second at length 32. There
was no unique item at lengths 64 or 128. The probe counts went from 2
to 64 to 128 and work went from 8,102 to 20,297 to 40,585. The first
doubling was 2.51×, over the 2.3× cutoff. It remains a growth miss.

## Reproduce and inspect

```sh
make tiers CHALLENGE=histogram
make tiers CHALLENGE=tree-cameras
make derived-test
make tiers-test
```

The first two commands print the source, derived equations and executable
guest Scheme for the current compiler. The [extra tests](test-derived.ss) exercise 17 other programs
in 4,971 comparisons against the original guest program and a separate
evaluator. They also reject unsupported recurrences and altered plans.
The [plan checker](lisp/derived/compiler.ss) reconstructs the equations
and code from the saved lowered source. That checks consistency. A bug
in the derivation could survive reconstruction, so the differential
tests matter. Neither check proves equivalence for all possible inputs.

The last command measures all 220 again, checks the historical comparisons,
recomputes the scores from raw costs and compares the report byte for byte.
The [original 160-program report](COMPLEXITY.md) retains its historical
compiler and measurements.
