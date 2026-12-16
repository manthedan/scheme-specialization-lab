# When can the compiler forget a value?

[Method and limitations](../../LIFETIMES.md) · [Saved plans and guest code](plans.scm) · [Isolated work counts](results.scm) · [All 220 scores](../../challenges/tiers/SCORES.md)

The full compiler won on **191 of 220** programs, up from **188**. The lifetime analysis solved 3 previous declines and improved 4 programs that previously required saved lessons. The other 213 measurements stayed identical.

## What changed in the full compiler

The [previous column](../../challenges/tiers/before-lifetime.scm) includes lessons. A dash means the compiler declined. All rows use the original inputs and thresholds. Numbers count guest transitions and collection charges, excluding compilation, elapsed time and integer bit costs.

| Program | n | Source | Previous compiler | Lifetime pass | Source / lifetime | Plan |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| [balance-points](../../challenges/tiers/easy.scm#L49) | 48 | 44,681 | 10,086 | 5,610 | 7.96× | live-return |
| [product-except-self](../../challenges/tiers/medium.scm#L1) | 48 | 44,537 | 9,942 | 5,466 | 8.15× | live-return |
| [fair-cuts](../../challenges/tiers/medium.scm#L8) | 48 | 49,835 | — | 6,351 | 7.85× | live-return |
| [even-square-mass](../../challenges/tiers/medium.scm#L30) | 48 | 87,170 | — | 9,469 | 9.21× | live-moments |
| [transpose-edit](../../challenges/tiers/hard.scm#L124) | 6 | 1,404,632 | — | 12,147 | 115.64× | live-rows |
| [trapped-rain](../../challenges/arena/beyond.scm#L45) | 48 | 47,225 | 10,902 | 6,426 | 7.35× | live-return |
| [odd-subarray-sum](../../challenges/arena/open.scm#L22) | 48 | 81,410 | 28,265 | 7,539 | 10.80× | live-moments |

## What works in isolation

A [fresh process](../../lifetime/isolated.ss) received the 220 source terms without problem labels, examples of answers, input generators or cost data. With the other optimizers and lesson library disconnected, it produced **30 plans**, of which **30** passed both correctness and growth checks and **28** also beat the source. It declined the remaining 190. These wins overlap with earlier methods. The problems were visible during development.

| Generated plan | Accepted | Won | No saving |
| --- | ---: | ---: | ---: |
| live-difference | 1 | 1 | 0 |
| live-intervals | 3 | 2 | 1 |
| live-rows | 20 | 19 | 1 |
| live-moments | 2 | 2 | 0 |
| live-return | 4 | 4 | 0 |

The integrated compiler keeps earlier base plans, then tries lifetime analysis before consulting lessons. That protects the fast width-three maximum. In isolation, the general traversal costs more than the source on that task and on wildcard matching.

## One traversal for histogram area, slice minima and moving extrema

The same [generator](../../lisp/derived/lifetime/order.ss) handles all three. It searches 64 pairs of order predicates and derives two consistent tie policies. No data structure of active starts is supplied. For a complete window the generated program emits as many copies as there are windows owned by each input position. The [runtime-width maximum](../../windows/examples.scm#L24) below is outside the scorecard. Inputs increase from zero and width is half the length plus one.

| n | Width | Source | Deque | Lifetimes | Source / lifetimes | Deque / lifetimes |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 16 | 9 | 5,452 | 8,220 | 5,534 | 0.99× | 1.49× |
| 32 | 17 | 17,796 | 17,106 | 11,014 | 1.62× | 1.55× |
| 64 | 33 | 63,604 | 34,290 | 21,974 | 2.89× | 1.56× |
| 128 | 65 | 239,700 | 68,658 | 43,894 | 5.46× | 1.56× |
| 256 | 129 | 929,812 | 137,394 | 87,734 | 10.60× | 1.57× |
| 512 | 257 | 3,661,716 | 284,336 | 175,414 | 20.87× | 1.62× |
| 1,024 | 513 | 14,532,244 | 568,752 | 350,774 | 41.43× | 1.62× |

Each input below has 4,096 items at width 2,049. A direct maximum over each slice checks both implementations. The lifetime pass uses ordinary guest recursion and closures. It can retain O(n) pending work even at small widths. The deque has k array slots. Neither bound includes the returned list.

| Input | Deque | Lifetimes | Deque / lifetimes |
| --- | ---: | ---: | ---: |
| increasing | 2,275,248 | 1,402,934 | 1.62× |
| decreasing | 2,400,077 | 1,271,894 | 1.89× |
| equal | 2,275,248 | 1,402,934 | 1.62× |
| mixed | 2,595,573 | 1,443,140 | 1.80× |

## How early is too early?

These are the row offsets extracted from recursive calls and the ages of completed rows that must still be available after each step. Age zero is the row just computed. The [gap example](../../lifetime/examples.scm) skips two rows on its long edge.

| Program | Read offsets (row, column) | Live row ages |
| --- | --- | --- |
| Edit distance | `((0 1) (1 0) (1 1))` | `(0)` |
| Adjacent-swap edits | `((0 1) (1 0) (1 1) (2 2))` | `(0 1)` |
| Gap example | `((0 1) (3 1))` | `(0 1 2)` |

We redirected reads of the oldest required row to the next newer row. The checker found these counterexamples by enumerating small inputs.

| Program | Inputs | Correct | Premature reuse |
| --- | --- | ---: | ---: |
| Adjacent-swap edits | `((0 0 1) (0 1 0))` | 1 | 2 |
| Gap example | `((0 0 0) (0))` | 3 | 4 |

## When values stay useful forever

The pass groups ages only if every future shift agrees about whether they contribute. It derives a polynomial in prefix sums for each observation and keeps only the powers it needs. The two additional [phase examples](../../lifetime/examples.scm) are outside the benchmark.

| Source | Reachable control states | Future classes | Scalar moment slots |
| --- | ---: | ---: | ---: |
| Odd-length sums | 2 | 2 | 4 |
| Even-length squared sums | 2 | 2 | 6 |
| Every third cube | 3 | 3 | 12 |
| Unobservable toggle | 2 | 1 | 2 |

## Every isolated plan

This table includes overlapping wins and both losses. Each comparison runs at the shared size in the [standard harness](../../challenges/tiers/measure.ss). The full compiler can choose a different plan.

| Program | n | Source | Previous compiler | Lifetime pass | Source / lifetime | Plan |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| [balance-points](../../challenges/tiers/easy.scm#L49) | 48 | 44,681 | 10,086 | 5,610 | 7.96× | live-return |
| [product-except-self](../../challenges/tiers/medium.scm#L1) | 48 | 44,537 | 9,942 | 5,466 | 8.15× | live-return |
| [fair-cuts](../../challenges/tiers/medium.scm#L8) | 48 | 49,835 | — | 6,351 | 7.85× | live-return |
| [even-square-mass](../../challenges/tiers/medium.scm#L30) | 48 | 87,170 | — | 9,469 | 9.21× | live-moments |
| [asymmetric-edit](../../challenges/tiers/medium.scm#L114) | 6 | 1,377,567 | 10,938 | 10,353 | 133.06× | live-rows |
| [bounded-weaves](../../challenges/tiers/medium.scm#L121) | 8 | 1,943,251 | 15,750 | 14,704 | 132.16× | live-rows |
| [slice-minima](../../challenges/tiers/hard.scm#L83) | 48 | 68,522 | 16,402 | 13,071 | 5.24× | live-intervals |
| [transpose-edit](../../challenges/tiers/hard.scm#L124) | 6 | 1,404,632 | — | 12,147 | 115.64× | live-rows |
| [common-embeddings](../../challenges/tiers/hard.scm#L142) | 6 | 700,541 | 8,970 | 8,068 | 86.83× | live-rows |
| [edit-distance](../../examples/edit-distance.scm#L1) | 7 | 6,182,832 | 11,755 | 10,707 | 577.46× | live-rows |
| [common-subseq](../../examples/common-subsequence.scm#L1) | 8 | 1,267,627 | 12,870 | 11,440 | 110.81× | live-rows |
| [paths](../../examples/lattice-paths.scm#L1) | 8 | 945,902 | 11,654 | 9,840 | 96.13× | live-rows |
| [subseq-count](../../challenges/subsequences.scm#L1) | 7 | 1,049,010 | 18,965 | 17,805 | 58.92× | live-rows |
| [deletion-cost](../../challenges/deletion-cost.scm#L1) | 8 | 2,881,350 | 14,886 | 13,957 | 206.44× | live-rows |
| [shortest-supersequence](../../challenges/arena/grids.scm#L1) | 8 | 2,262,897 | 13,510 | 12,197 | 185.53× | live-rows |
| [wildcard-match](../../challenges/arena/grids.scm#L6) | 8 | 1,104 | 11,542 | 10,613 | 0.10× | live-rows |
| [time-warp](../../challenges/arena/grids.scm#L12) | 6 | 786,485 | 9,798 | 9,203 | 85.46× | live-rows |
| [dot-subsequences](../../challenges/arena/grids.scm#L18) | 6 | 687,059 | 8,862 | 7,960 | 86.31× | live-rows |
| [delannoy](../../challenges/arena/grids.scm#L23) | 6 | 543,251 | 7,926 | 6,808 | 79.80× | live-rows |
| [disjoint-paths](../../challenges/arena/grids.scm#L27) | 8 | 1,286,932 | 12,870 | 11,440 | 112.49× | live-rows |
| [line-alignment](../../challenges/arena/grids.scm#L32) | 6 | 1,315,229 | 9,810 | 9,009 | 145.99× | live-rows |
| [noncrossing-near](../../challenges/arena/grids.scm#L37) | 6 | 812,891 | 10,266 | 9,580 | 84.85× | live-rows |
| [histogram](../../challenges/arena/beyond.scm#L9) | 48 | 109,634 | 16,882 | 13,551 | 8.09× | live-intervals |
| [trapped-rain](../../challenges/arena/beyond.scm#L45) | 48 | 47,225 | 10,902 | 6,426 | 7.35× | live-return |
| [sliding-max](../../challenges/arena/beyond.scm#L59) | 64 | 7,633 | 4,495 | 21,235 | 0.36× | live-intervals |
| [alignment-count](../../challenges/arena/combinations.scm#L41) | 6 | 101,562 | 8,178 | 7,276 | 13.96× | live-rows |
| [least-crossing](../../challenges/arena/combinations.scm#L47) | 7 | 452,924 | 12,294 | 11,436 | 39.61× | live-rows |
| [match-multiplicity](../../challenges/arena/combinations.scm#L53) | 6 | 700,541 | 8,970 | 8,068 | 86.83× | live-rows |
| [odd-subarray-sum](../../challenges/arena/open.scm#L22) | 48 | 81,410 | 28,265 | 7,539 | 10.80× | live-moments |
| [max-window-sum](../../challenges/arena/open.scm#L54) | 48 | 63,152 | 4,609 | 4,849 | 13.02× | live-difference |

## Verification

The [checker](../../lifetime/check.ss) ran 10,736 additional source/input comparisons and 15,182 generated executions, including both tie policies. It checked all 1,538 Boolean read patterns and loop-entry choices through seven states against explicit futures. It also rejected 8 unsupported or unsuitable programs and refused altered evidence and code. These are bounded checks. The [method](../../LIFETIMES.md) describes the assumptions behind the transformations.

Run `make lifetime-test` to regenerate the isolated results, `make tiers-test` for the full rerun and `make reports` to build all current tables.
