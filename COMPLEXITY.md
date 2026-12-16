# Time complexity of 160 recursive Scheme programs

The current compiler generated 133 programs that agreed with the reference cases and met their measured growth targets. **123 used fewer work units on the shared input.** The remaining 27 have no generated version. A growth pass alone does not imply a better asymptotic bound.

| Evaluation | Programs | Growth passes | Also cheaper |
|---|---:|---:|---:|
| [Original examples](CHALLENGES.md) | 20 | 20 | 19 |
| [First expansion](ARENA.md) | 100 | 87 | 80 |
| [Second expansion](REFLECTION.md) | 40 | 26 | 24 |
| **Total** | **160** | **133** | **123** |

The tables compare the **actual source and generated guest code**. Each name links to the relevant definition. These are analytical time bounds derived by reading the recurrences and representations. The benchmark measures finite runs separately. Discovery and compilation happen before the timed computation. A missing plan leaves the original as the only implementation evaluated.

**How to read the rows**  
Use worst-case inputs for the stated problem domain. Count scalar arithmetic and comparisons at unit cost, including on exact integers. Large counts and products can cost more in bit operations. Here n counts list elements or tree nodes. For two lists both lengths are n unless stated otherwise. A full grid of lengths m and n costs Θ((m+1)(n+1)). A batch includes building an index and answering n requests over n entries.

- **†** assumes bounded collision buckets in the deterministic hash trie. One may multiply the bound by the largest bucket size for an upper bound. Linear hash workloads can become quadratic and Three Sum can become cubic. Ordered AVL operations have logarithmic worst-case cost without this assumption.
- **R** is the sum of the numbers of distinct reachable values over all stages, including the seed. For bounded integer magnitudes R is O(n²), and for arbitrary values it can be exponential. The fixed-target bitmap rows assume nonnegative integer shifts.
- **φ, ρ, τ, λ and κ** are exponential bases of approximately 1.618, 1.466, 1.839, 1.380 and 1.755. Their recurrences and the grid counts are explained [after the tables](#derivations-and-limits).
- **P** labels the original examples. **A** and **B** label the first and second expansions in benchmark order. The [results for P](challenges/baseline.scm), [A](challenges/arena-baseline.scm) and [B](challenges/extra-baseline.scm) contain the raw work counts.

## Original twenty

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| P01 | [nonadjacent](examples/nonadjacent.scm#L1) | Θ(φⁿ) | Θ(n) | Skip one or take the head and skip its neighbor. Two suffix answers suffice. |
| P02 | [trading](examples/trades.scm#L1) | Θ(2ⁿ) | Θ(n) | Both holding states branch twice. Share the two states per day. |
| P03 | [positive-run](examples/longest-run.scm#L1) | Θ(n²) | Θ(n) | All-positive input rescans every suffix. Keep its starting run and best run. |
| P04 | [max-subarray](challenges/max-subarray.scm#L1) | Θ(n²) | Θ(n) | Reuse the best sum starting here and the best sum anywhere later. |
| P05 | [stair-cost](challenges/min-stairs.scm#L1) | Θ(φⁿ) | Θ(n) | One-step and two-step costs recur on the same suffixes. |
| P06 | [climbing](challenges/climbing.scm#L1) | Θ(φⁿ) | Θ(n) | Add two saved suffix counts instead of rebuilding both trees. |
| P07 | [edit-distance](examples/edit-distance.scm#L1) | Θ((3+2√2)ⁿ/√n) | Θ(n²) | Disjoint inputs force three calls per interior cell. Fill the suffix grid once. |
| P08 | [common-subseq](examples/common-subsequence.scm#L1) | Θ(4ⁿ/√n) | Θ(n²) | A mismatch explores both skips. Share each pair of suffixes. |
| P09 | [paths](examples/lattice-paths.scm#L1) | Θ(4ⁿ/√n) | Θ(n²) | The search enumerates lattice paths. The grid counts them by endpoint. |
| P10 | [subseq-count](challenges/subsequences.scm#L1) | Θ(4ⁿ) | Θ(n²) | The benchmark uses lengths 2n and n. Repeated symbols produce a binomial tail of size Θ(4ⁿ). |
| P11 | [deletion-cost](challenges/deletion-cost.scm#L1) | Θ(4ⁿ/√n) | Θ(n²) | Try deleting either head on a mismatch. Share boundaries and interior cells. |
| P12 | [diameter](examples/tree-diameter.scm#L1) | Θ(n²) | Θ(n) | A skew tree recomputes child heights. Return height with diameter. |
| P13 | [subtree-sum](examples/subtree-sum.scm#L1) | Θ(n²) | Θ(n) | Carry subtree mass and maximum together. |
| P14 | [frequency](examples/frequency.scm#L1) | Θ(n²) | Θ(n)† | Build counts once for all n queries. |
| P15 | [subtotal](examples/by-key.scm#L1) | Θ(n²) | Θ(n)† | One running subtotal per requested category. |
| P16 | [outside](examples/except.scm#L1) | Θ(n²) | Θ(n)† | Maintain a global sum and a correction per category. |
| P17 | [mismatches](challenges/mismatches.scm#L1) | Θ(n) | Θ(n) | Only a diagonal is reachable. Both versions also count any unmatched tail. |
| P18 | [two-sum](challenges/two-sum.scm#L1) | Θ(n²) | Θ(n)† | A set of suffix keys answers complement queries without pairing an item with itself. |
| P19 | [inversions](challenges/inversions.scm#L1) | Θ(n²) | Θ(n log n) | Replace the count of smaller later elements with an AVL prefix sum. |
| P20 | [subset](challenges/subset.scm#L1) | Θ(2ⁿ) | Θ(n) | For target 13 and nonnegative integers use 14 bits. Signed or fractional shifts use R†. |

## Choices and jumps

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A01 | [decode-digits](challenges/arena/decisions.scm#L2) | Θ(φⁿ) | Θ(n) | A run of ones permits every single-digit and two-digit choice. |
| A02 | [frog-energy](challenges/arena/decisions.scm#L7) | Θ(φⁿ) | Θ(n) | Keep both successor energies and the neighboring heights. |
| A03 | [take-ends-of-pair](challenges/arena/decisions.scm#L14) | Θ(φⁿ) | Θ(n) | Each step skips one element or consumes two as a pair. |
| A04 | [spaced-donations](challenges/arena/decisions.scm#L19) | Θ(ρⁿ) | Θ(n) | Skip one or take the donation and advance three places. |
| A05 | [tilings-with-holes](challenges/arena/decisions.scm#L24) | Θ(φⁿ) | Θ(n) | An unblocked board has both one-cell and two-cell choices. |
| A06 | [ticket-cover](challenges/arena/decisions.scm#L30) | Θ(ρⁿ) | Θ(n) | Compare a day and a three-day pass using saved costs. |
| A07 | [stone-game-front](challenges/arena/decisions.scm#L36) | Θ(φⁿ) | Θ(n) | Two possible moves reuse the next two score differences. |
| A08 | [segment-products](challenges/arena/decisions.scm#L41) | Θ(φⁿ) | Θ(n) | The two block lengths share all shorter suffix products. |
| A09 | [split-into-triples](challenges/arena/decisions.scm#L46) | Θ(n) | Θ(n) | Equal first two items and a strictly consecutive triple are mutually exclusive. At most one call fires. |
| A10 | [meal-bundles](challenges/arena/decisions.scm#L55) | Θ(τⁿ) | Θ(n) | Every interior state evaluates bundle sizes one, two and three. |

## Repeated scans

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A11 | [single-trade](challenges/arena/scans.scm#L1) | Θ(n²) | Θ(n) | Keep the highest future price alongside best profit. |
| A12 | [increasing-run](challenges/arena/scans.scm#L5) | Θ(n²) | Θ(n) | An ascending list causes a complete run scan at each start. |
| A13 | [constant-slices](challenges/arena/scans.scm#L10) | Θ(n²) | Θ(n) | A constant list exposes all suffixes. Add their reused run lengths. |
| A14 | [arithmetic-slices](challenges/arena/scans.scm#L15) | Θ(n²) | Θ(n) | Cache how long the current equal-difference run continues. |
| A15 | [peak-suffix-mass](challenges/arena/scans.scm#L21) | Θ(n²) | Θ(n) | Accumulate the suffix sum and its maximum. |
| A16 | [visible-buildings](challenges/arena/scans.scm#L25) | Θ(n²) | Θ(n) | A saved skyline maximum replaces each height rescan. |
| A17 | [suffix-products](challenges/arena/scans.scm#L29) | Θ(n²) | Θ(n) | Multiply once per element and accumulate products. |
| A18 | [max-absolute-slice](challenges/arena/scans.scm#L33) | Θ(n²) | Θ(n) | Carry the high and low starting sums with the best absolute sum. |
| A19 | [binary-inversions](challenges/arena/scans.scm#L38) | Θ(n²) | Θ(n) | A block of ones before zeros forces repeated scans. Keep the remaining zero count. |
| A20 | [best-sightseeing](challenges/arena/scans.scm#L42) | Θ(n²) | Θ(n) | Keep the best later score discounted by its distance. |

## Two sequences

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A21 | [shortest-supersequence](challenges/arena/grids.scm#L1) | Θ(4ⁿ/√n) | Θ(n²) | Disjoint lists force both possible head choices. |
| A22 | [wildcard-match](challenges/arena/grids.scm#L6) | Θ(4ⁿ/√n) | Θ(n²) | A run of wildcards before an impossible literal forces both branches. Early matches can be much cheaper. |
| A23 | [time-warp](challenges/arena/grids.scm#L12) | Θ((3+2√2)ⁿ/√n) | Θ(n²) | Three predecessor costs share a rectangular grid. |
| A24 | [dot-subsequences](challenges/arena/grids.scm#L18) | Θ((3+2√2)ⁿ/√n) | Θ(n²) | Take both heads or skip either. Each suffix pair is computed once. |
| A25 | [delannoy](challenges/arena/grids.scm#L23) | Θ((3+2√2)ⁿ/√n) | Θ(n²) | The three recursive moves count horizontal, vertical and diagonal paths. |
| A26 | [disjoint-paths](challenges/arena/grids.scm#L27) | Θ(4ⁿ/√n) | Θ(n²) | Distinct symbols remove all obstacles, leaving two possible moves. |
| A27 | [line-alignment](challenges/arena/grids.scm#L32) | Θ((3+2√2)ⁿ/√n) | Θ(n²) | Two gap choices and a paired score share one grid. |
| A28 | [noncrossing-near](challenges/arena/grids.scm#L37) | Θ((3+2√2)ⁿ/√n) | Θ(n²) | Equal symbols enable both skips and the diagonal everywhere. |
| A29 | [common-block](challenges/arena/grids.scm#L43) | Θ(4ⁿ/√n) | No plan | Both skips recur and a prefix helper runs at every interior node. The compiler cannot yet fuse these grids. |
| A30 | [zip-product](challenges/arena/grids.scm#L50) | Θ(n) | Θ(n) | Only simultaneous tails are used. Work is linear in the shorter length. |

## Trees

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A31 | [balanced-splits](challenges/arena/trees.scm#L2) | Θ(n²) | Θ(n) | Compute leaf counts alongside the number of balanced splits. |
| A32 | [tree-tilt](challenges/arena/trees.scm#L7) | Θ(n²) | Θ(n) | Pass each child sum up with its accumulated tilt. |
| A33 | [external-path](challenges/arena/trees.scm#L14) | Θ(n²) | Θ(n) | Combine mass and weighted path length in one visit. |
| A34 | [unival-subtrees](challenges/arena/trees.scm#L18) | Θ(n²) | Θ(n) | Pair the subtree count with the smallest and largest leaves. |
| A35 | [deepest-leaf-sum](challenges/arena/trees.scm#L24) | Θ(n²) | Θ(n) | A skew tree repeatedly measures its long branch. Cache heights with sums. |
| A36 | [subtree-range](challenges/arena/trees.scm#L31) | Θ(n²) | Θ(n) | Reuse both extrema to check the range at every parent. |
| A37 | [height-violations](challenges/arena/trees.scm#L39) | Θ(n²) | Θ(n) | Return height with the count of unbalanced branches. |
| A38 | [max-split-product](challenges/arena/trees.scm#L46) | Θ(n²) | Θ(n) | Cache each child sum and best split. |
| A39 | [ordered-branches](challenges/arena/trees.scm#L51) | Θ(n²) | Θ(n) | Use the left maximum and right minimum already computed for the children. |
| A40 | [mirror-symmetry](challenges/arena/trees.scm#L58) | Θ(n) | No plan | The original compares paired subtrees once. The tree pass requires a unary fold. |

## Query batches

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A41 | [latest-reading](challenges/arena/queries.scm#L2) | Θ(n²) | Θ(n)† | Missing keys force full scans. Keep the first matching record per key. |
| A42 | [per-key-high](challenges/arena/queries.scm#L5) | Θ(n²) | Θ(n)† | Cache a maximum per key with zero as a floor. |
| A43 | [ledger-reset](challenges/arena/queries.scm#L9) | Θ(n²) | Θ(n)† | Process each reset or deposit once, maintaining one balance per key. |
| A44 | [parity-by-key](challenges/arena/queries.scm#L14) | Θ(n²) | Θ(n)† | Toggle the parity bit for the affected key. |
| A45 | [power-bucket](challenges/arena/queries.scm#L18) | Θ(n²) | Θ(n)† | Index totals by the square of the item. |
| A46 | [mismatch-penalty](challenges/arena/queries.scm#L21) | Θ(n²) | Θ(n)† | Apply a common penalty to all keys plus a correction at the matching key. |
| A47 | [first-position](challenges/arena/queries.scm#L25) | Θ(n²) | Θ(n)† | Track a shared positional offset and reset one key per input item. |
| A48 | [weighted-votes](challenges/arena/queries.scm#L29) | Θ(n²) | Θ(n)† | A shared negative vote and a per-key correction replace repeated tallies. |
| A49 | [rank-requests](challenges/arena/queries.scm#L34) | Θ(n²) | Θ(n log n) | Build the ordered index once, then sum strictly smaller keys per request. |
| A50 | [nearest-distance](challenges/arena/queries.scm#L37) | Θ(n²) | No plan | The generated index family lacks predecessor and successor distance queries. |

## Pair searches

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A51 | [duplicate-key](challenges/arena/pairs.scm#L1) | Θ(n²) | Θ(n)† | A suffix set replaces the search for each repeated key. |
| A52 | [double-exists](challenges/arena/pairs.scm#L5) | Θ(n²) | Θ(n)† | Probe both twice and half the current value. |
| A53 | [gap-three](challenges/arena/pairs.scm#L10) | Θ(n²) | Θ(n)† | Probe the two possible neighbors at distance three. |
| A54 | [square-partner](challenges/arena/pairs.scm#L16) | Θ(n²) | Θ(n)† | Store squares of later values as the membership keys. |
| A55 | [equal-pair-count](challenges/arena/pairs.scm#L21) | Θ(n²) | Θ(n)† | Add the frequency of the current value in the tail. |
| A56 | [zero-sum-pairs](challenges/arena/pairs.scm#L25) | Θ(n²) | Θ(n)† | Read the count at the negated key. |
| A57 | [distinct-count](challenges/arena/pairs.scm#L29) | Θ(n²) | Θ(n)† | Count a value only when the tail contains no further copy. |
| A58 | [max-frequency](challenges/arena/pairs.scm#L34) | Θ(n²) | Θ(n)† | Keep the largest updated suffix frequency. |
| A59 | [harmonious-pairs](challenges/arena/pairs.scm#L38) | Θ(n²) | Θ(n)† | Two adjacent-key lookups count pairs at distance one. |
| A60 | [disjoint-sum-pairs](challenges/arena/pairs.scm#L44) | Θ(n²) | No plan | A match removes a later item. The next list is no longer just a suffix. |

## Ordered keys

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A61 | [increasing-subsequence](challenges/arena/order.scm#L1) | Θ(2ⁿ) | Θ(n log n) | Every subset of an increasing positive list is feasible. Query the best score strictly above a key. |
| A62 | [decreasing-weight](challenges/arena/order.scm#L8) | Θ(2ⁿ) | Θ(n log n) | A descending sequence below the initial ceiling permits every choice. Cache weighted maxima below each key. |
| A63 | [increasing-count](challenges/arena/order.scm#L15) | Θ(2ⁿ) | Θ(n log n) | A strict range sum counts increasing continuations without enumerating them. |
| A64 | [reverse-pairs](challenges/arena/order.scm#L22) | Θ(n²) | Θ(n log n) | Insert doubled keys. Count keys strictly below the current value. |
| A65 | [positive-pair-sum](challenges/arena/order.scm#L27) | Θ(n²) | Θ(n log n) | Count later values strictly above the negated head. |
| A66 | [discounted-pairs](challenges/arena/order.scm#L31) | Θ(n²) | Θ(n log n) | Sum later prices below the current price. |
| A67 | [range-pairs](challenges/arena/order.scm#L36) | Θ(n²) | Θ(n log n) | Two prefix counts give the number in the inclusive integer band. |
| A68 | [min-removals](challenges/arena/order.scm#L43) | Θ(2ⁿ) | No plan | An increasing list branches at every item. This minimum-cost recurrence lacks a supported range update. |
| A69 | [next-greater-sum](challenges/arena/order.scm#L51) | Θ(n²) | Θ(n) | Discard a candidate if a nearer value is at least as high. Sum surviving first hits. |
| A70 | [right-smaller-max](challenges/arena/order.scm#L55) | Θ(n²) | Θ(n log n) | Take the largest prefix count over all suffix indexes. |

## Sums and budgets

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A71 | [target-signs](challenges/arena/sums.scm#L1) | Θ(2ⁿ) | Θ(R)† | Combine equal signed sums while retaining multiplicity. Unit weights give quadratic state work. |
| A72 | [exact-change](challenges/arena/sums.scm#L7) | Θ(2ⁿ) | Θ(n) | Only sums 0 through 7 survive on nonnegative integers. Keep the count for each sum. |
| A73 | [balanced-scales](challenges/arena/sums.scm#L14) | Θ(2ⁿ) | Θ(R)† | An odd total can force all assignments. Signed choices require both directions of the reachable set. |
| A74 | [two-of-each](challenges/arena/sums.scm#L20) | Θ(3ⁿ) | Θ(n) | Zero, one or two copies of each item update a fixed 20-bit set. |
| A75 | [squared-budget](challenges/arena/sums.scm#L27) | Θ(2ⁿ) | Θ(n) | Integer squares are nonnegative. Only totals through 65 matter. |
| A76 | [ternary-signed-count](challenges/arena/sums.scm#L33) | Θ(3ⁿ) | Θ(R)† | Merge equal totals from positive, negative and unused choices. Count repeated paths. |
| A77 | [packing-with-fee](challenges/arena/sums.scm#L40) | Θ(2ⁿ) | Θ(n) | A unit fee makes each nonnegative item heavier. A fixed bitmap tracks the required shift of 15. |
| A78 | [bounded-knapsack](challenges/arena/sums.scm#L47) | Θ(n²¹) | Θ(n) | Positive integer weights and capacity 20 allow at most 20 takes. Zero weights permit Θ(2ⁿ). See the budget note. |
| A79 | [min-partition-gap](challenges/arena/sums.scm#L54) | Θ(2ⁿ) | Θ(R)† | Keep all attainable differences and minimize the terminal absolute value once per distinct difference. |
| A80 | [target-cardinality](challenges/arena/sums.scm#L60) | Θ(2ⁿ) | No plan | Both calls run even after the count goes negative. Two moving parameters remain unsupported. |

## Finite states

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A81 | [stock-cooldown](challenges/arena/states.scm#L1) | Θ(κⁿ) | Θ(n) | The two holding modes share suffix results. Selling advances two days. |
| A82 | [two-transactions](challenges/arena/states.scm#L9) | Θ(n⁴) | Θ(n) | At most four trade events can be selected. Cache holding status and remaining sales. |
| A83 | [alternating-sum](challenges/arena/states.scm#L16) | Θ(2ⁿ) | Θ(n) | Each subsequence branches on take or skip. Carry both sign modes. |
| A84 | [one-free-stair](challenges/arena/states.scm#L23) | Θ(nφⁿ) | Θ(n) | A Fibonacci path offers linearly many positions to spend the coupon. Share both coupon states. |
| A85 | [monotone-flips](challenges/arena/states.scm#L32) | Θ(n²) | Θ(n) | Each possible switch to all ones scans its suffix. Cache both modes. |
| A86 | [ordered-triples](challenges/arena/states.scm#L39) | Θ(n³) | Θ(n) | Three blocks of 0, 1, 0 give cubically many matches. Cache progress through the pattern. |
| A87 | [paint-houses](challenges/arena/states.scm#L47) | Θ(2ⁿ) | Θ(n) | Each house after the first has two available colors. Cache the previous color. |
| A88 | [single-deletion](challenges/arena/states.scm#L57) | Θ(n³) | Θ(n) | Every start tries deletion positions, each with a suffix scan. Save the two starting scores. |
| A89 | [odd-selection](challenges/arena/states.scm#L64) | Θ(2ⁿ) | Θ(n) | Route each bit to a finite parity state rather than exploring all subsets. |
| A90 | [choose-four](challenges/arena/states.scm#L70) | Θ(n⁴) | Θ(n) | The recursion stops upon the fourth choice. Share the five remaining-count states. |

## Other challenges

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| A91 | [three-sum](challenges/arena/beyond.scm#L2) | Θ(n³) | Θ(n²)† | The outer loop remains. The inner pair search builds a suffix set for each fixed first item. |
| A92 | [histogram](challenges/arena/beyond.scm#L9) | Θ(n²) | No plan | Every start extends a running minimum. The current first-hit rule does not compute both boundaries. |
| A93 | [zero-sum-slices](challenges/arena/beyond.scm#L16) | Θ(n²) | Θ(n)† | Shift one global offset and count matching prefix sums. |
| A94 | [daily-warmer](challenges/arena/beyond.scm#L21) | Θ(n²) | Θ(n) | Pop dominated temperatures and recover distance from stored positions. |
| A95 | [container-water](challenges/arena/beyond.scm#L26) | Θ(n²) | No plan | The source checks every pair of walls. No two-pointer elimination rule was derived. |
| A96 | [majority-vote](challenges/arena/beyond.scm#L31) | Θ(n²) | No plan | Each potential majority triggers a whole-list count and length calculation. |
| A97 | [longest-palindrome](challenges/arena/beyond.scm#L39) | Θ(n⁴) | No plan | Every suffix tries shorter prefixes. Each linked-list palindrome check can itself take quadratic time. |
| A98 | [trapped-rain](challenges/arena/beyond.scm#L45) | Θ(n²) | No plan | The left maximum changes while a helper rescans the right. No combined plan was emitted. |
| A99 | [longest-distinct](challenges/arena/beyond.scm#L52) | Θ(n²) | No plan | With decimal digits the distinct prefix is bounded, but finding the end rescans every suffix. An unbounded alphabet permits Θ(n³). |
| A100 | [sliding-max](challenges/arena/beyond.scm#L59) | Θ(n) | No plan | Three-item windows already take constant work each. This list-valued output has no specialized plan. |

## First matches

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| B01 | [shop-discounts](challenges/arena/neighbors.scm#L3) | Θ(n²) | Θ(n) | Find the first later price no greater than the head. Sum the discounts. |
| B02 | [next-drop](challenges/arena/neighbors.scm#L8) | Θ(n²) | Θ(n) | The first strictly lower price determines each loss. The stack preserves its value. |
| B03 | [peak-wait](challenges/arena/neighbors.scm#L12) | Θ(n²) | Θ(n) | Keep equal candidates for an inclusive threshold and recover the maximum wait. |
| B04 | [level-changes](challenges/arena/neighbors.scm#L17) | Θ(n²) | Θ(n) | An equal-valued nearer item makes the farther copy redundant for every future change query. |
| B05 | [barrier-area](challenges/arena/neighbors.scm#L22) | Θ(n²) | Θ(n) | Keep the first shorter barrier and its distance. Multiply by the current height. |
| B06 | [recovery-cost](challenges/arena/neighbors.scm#L28) | Θ(n²) | Θ(n) | Use both distance and value from the first higher candidate. |
| B07 | [next-ceiling](challenges/arena/neighbors.scm#L33) | Θ(n²) | Θ(n) | An equality-or-greater test admits safe popping on strictly smaller values. |
| B08 | [repeat-distance](challenges/arena/neighbors.scm#L38) | Θ(n²) | No plan | A nearer different value cannot hide a farther equal one. An equality index would be needed. |
| B09 | [threshold-jump](challenges/arena/neighbors.scm#L43) | Θ(n²) | No plan | A five-unit margin falls outside the order-only proof. |
| B10 | [second-greater](challenges/arena/neighbors.scm#L48) | Θ(n²) | No plan | The helper needs a second hit. A first-hit dominance argument is insufficient. |

## Schedules and local choices

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| B11 | [skip-one-practice](challenges/arena/schedules.scm#L1) | Θ(φⁿ) | Θ(n) | Choosing the first activity forces the other one next. Reuse two eligibility states. |
| B12 | [bandwidth-blocks](challenges/arena/schedules.scm#L8) | Θ(φⁿ) | Θ(n) | Compare a singleton and a two-item block using saved suffix costs. |
| B13 | [even-run-tilings](challenges/arena/schedules.scm#L13) | Θ(λⁿ) | Θ(n) | All zeros allow tiles of length one and four. Cache the necessary suffixes. |
| B14 | [three-colour-runs](challenges/arena/schedules.scm#L21) | Θ(2ⁿ) | Θ(n) | Two possible colors follow the first choice. Store the cost by previous color. |
| B15 | [sign-runs](challenges/arena/schedules.scm#L30) | Θ(n²) | Θ(n) | Alternating signs trigger long overlapping scans. Preserve the initial run at each suffix. |
| B16 | [inventory-cycle](challenges/arena/schedules.scm#L35) | Θ((1+√2)ⁿ) | Θ(n) | Three inventory states allow a hold and moves to adjacent states. Cache the three profits. |
| B17 | [equal-sum-splits](challenges/arena/schedules.scm#L44) | Θ(n²) | No plan | A changing prefix sum is paired with a repeated suffix sum. |
| B18 | [best-day-pair](challenges/arena/schedules.scm#L52) | Θ(n²) | Θ(n) | Reuse a delayed minimum instead of rescanning future prices. |
| B19 | [budgeted-replacements](challenges/arena/schedules.scm#L59) | Θ(n²) | Θ(n) | All ones force long scans. Maintain prefix lengths for zero, one and two remaining replacements. |
| B20 | [pair-removal](challenges/arena/schedules.scm#L66) | Θ(φⁿ) | Θ(n) | Two possible removal lengths reuse the next two charges. |

## Combined queries

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| B21 | [dice-parity](challenges/arena/combinations.scm#L1) | Θ(3ⁿ) | Θ(n) | Three assignments per bit combine into counts for sums 0 through 5. |
| B22 | [prime-gap-pairs](challenges/arena/combinations.scm#L9) | Θ(n²) | Θ(n)† | Four point queries per head count later differences of 2, 3, 5 or 7. |
| B23 | [longest-step-chain](challenges/arena/combinations.scm#L18) | 2^Θ(n) | Θ(n)† | Repeated blocks of 1, 2, 3 and so on give exponentially many choices. Store the best score at each required next key. |
| B24 | [exact-segments](challenges/arena/combinations.scm#L27) | Θ(n²) | No plan | The running total and the length both change. A single shifted key cannot yet express the requested length sum. |
| B25 | [affine-subarrays](challenges/arena/combinations.scm#L34) | Θ(n²) | Θ(n)† | Subtract three from each entry and count equal prefix sums with a moving offset. |
| B26 | [alignment-count](challenges/arena/combinations.scm#L41) | Θ((3+2√2)ⁿ/√n) | Θ(n²) | Matching symbols allow all three moves everywhere. |
| B27 | [least-crossing](challenges/arena/combinations.scm#L47) | Θ(4ⁿ/√n) | Θ(n²) | Both skip costs are evaluated at every interior position. |
| B28 | [match-multiplicity](challenges/arena/combinations.scm#L53) | Θ((3+2√2)ⁿ/√n) | Θ(n²) | Inclusion and exclusion revisit the same three suffix pairs. Each cell is filled once. |
| B29 | [reward-below](challenges/arena/combinations.scm#L58) | Θ(n²) | No plan | A weighted comparison on record keys needs an ordered batch index for records. |
| B30 | [per-key-streak](challenges/arena/combinations.scm#L61) | Θ(n²) | Θ(n)† | A matching record either increments or resets one streak. |

## Further tests

| ID | Program | Naive time | Specialized time | Why |
|---|---|---|---|---|
| B31 | [four-sum](challenges/arena/open.scm#L2) | Θ(n⁴) | No plan | A no-solution input explores all four-item choices before failing. |
| B32 | [shortest-cover](challenges/arena/open.scm#L8) | Θ(n) | No plan | Positive whole entries reach the fixed threshold 100 in at most 100 steps. Arbitrarily small fractions permit Θ(n²). |
| B33 | [stock-span](challenges/arena/open.scm#L15) | Θ(n²) | No plan | Equal prices force repeated scans. The helper counts until a barrier rather than returning the first hit. |
| B34 | [odd-subarray-sum](challenges/arena/open.scm#L22) | Θ(n²) | No plan | Each suffix recomputes a running sum and alternates parity. |
| B35 | [longest-zigzag](challenges/arena/open.scm#L28) | Θ(n²) | No plan | A skew tree with alternating child directions repeats long paths. The tree rule lacks direction modes. |
| B36 | [sum-leaf-distances](challenges/arena/open.scm#L34) | Θ(n³) | Θ(n) | A skew tree nests depth scans inside subtree scans. Fuse leaf count, depth sum and distance sum. |
| B37 | [subtree-means](challenges/arena/open.scm#L44) | Θ(n²) | Θ(n) | Cache child sums and leaf counts to compare means by cross-multiplication. |
| B38 | [max-window-sum](challenges/arena/open.scm#L54) | Θ(n²) | No plan | The window grows with the list. Each start recomputes its length and sum. |
| B39 | [suffix-leaders](challenges/arena/open.scm#L63) | Θ(n²) | No plan | The suffix maximum is recomputed at every step and the output is a filtered list. |
| B40 | [increasing-triplet](challenges/arena/open.scm#L68) | Θ(n³) | No plan | Two long blocks of 1s then 2s create many pairs but no triple. The remaining search scans later items. |

## Derivations and limits

### List recursion

Each fixed-size [discovered tuple](lisp/domains/recursion.ss) is updated once per item. In a naive search, branches advancing by lengths in a set J contribute one subcall per length. The exponential base b solves the equation that the sum of b to the power −j over J is one. The jumps are {1,2} for φ, {1,3} for ρ, {1,2,3} for τ and {1,4} for λ. These give the full branching cases, such as an unblocked board.

For cooldown trading, write A and B for the two holding modes. Ignoring constant work, A(n) = A(n−1) + B(n−1) and B(n) = B(n−1) + A(n−2). Thus κ is the largest real root of κ(κ−1)² = 1. Inventory with three stock levels has a self-loop and edges between adjacent levels. Its largest growth factor is 1+√2. In contrast, a fixed limit of four choice events gives Θ(n⁴) possible terminal choices in the worst case.

### Two-dimensional recursion

With only horizontal and vertical choices, the number of routes through an n by n grid is the central binomial coefficient, Θ(4ⁿ/√n). A diagonal choice as well gives the central Delannoy number, Θ((3+2√2)ⁿ/√n). Its generating function is 1/√(1−6z+z²). For an equal-sided grid the total cost of draining the last row or column stays within a constant factor of the path count. Conditional on the number of diagonals, the chance of a final run of at least k moves in one specified direction is at most 2⁻ᵏ.

For common-block, each interior call also scans the equal prefix. Calls capable of scanning at least k items must still have k elements on both sides. Their count is bounded by the two-move path count on a side reduced by k−1. Summing these geometrically decreasing bounds preserves the displayed order. For subseq-count with lengths 2n and n, the all-equal case has a number of leaves equal to the sum of binomial coefficients (2n choose j) for j from 0 through n.

The [grid compiler](lisp/structural/grid.ss) evaluates every cell for rectangular plans. The same schedule can lose to a short-circuiting original. On identical inputs edit distance follows just the diagonal in the original. A program whose only dependency is diagonal gets a separate one-path schedule.

### Collection and budget assumptions

An ordered range query or insertion visits O(log(d+1)) nodes for d distinct keys. The table gives the worst case with up to n distinct keys. Query batches take Θ(nq) scan work in the worst case for q requests, versus Θ(n+q) with short hash buckets or O((n+q)log(n+1)) with an ordered index.

The [support compiler](lisp/structural/translations.ss) can discard totals above a fixed target only when all shifts are nonnegative integers. A bitmap for target T uses O(n⌈(T+1)/64⌉) charged word work within the supported range. Counting paths needs multiplicities. Signed and fractional shifts use sparse support instead, with time Θ(R) under the hash assumption. For integer inputs of total absolute weight S, the signed sum cases have R ≤ (n+1)(2S+1). Powers of two can yield a different sum for every subset.

For bounded-knapsack, all unit weights are the worst positive integer input. With fixed capacity 20 the source can take at most 20 items, then keeps skipping to the end. Summing all choices of up to 20 takes over all prefix lengths gives Θ(n²¹). The exponential upper bound O(2ⁿ) becomes tight when zeros are allowed or capacity grows to fit every item. The generated array program fills n(B+1) cells for capacity B. With persistent radix arrays each operation costs O(1+log₁₆(B+1)), a constant for B = 20. The compiler limits B to 4,095 and falls back to the original for a negative or fractional cost.

### Tree shapes and other traps

The tree rows take a worst case over shapes. A subtree rescan at each node costs Θ(n²) on a chain of branches and usually Θ(n log n) on a balanced tree. In sum-leaf-distances the depth helper itself rescans leaf counts, adding another factor on a skew tree. The generated tree folds compute a fixed tuple per node.

The palindrome program indexes a linked list repeatedly. On a prefix of length j, comparing mirrored items can cost Θ(j²). The input consisting of 2k copies of a, then k of b, then k of a forces Θ(k) starting positions to try Θ(k) long candidate prefixes, each with Θ(k) successful comparisons at linear indexing cost. This realizes the quartic bound.

The step-chain search can consider at least two copies of each successive value in a sequence of doubled blocks. That already gives exponentially many successful paths. A point index keyed by the next required value avoids enumerating those paths. The [first-hit proof](REFLECTION.md) is different. It proves when the next item makes a farther one irrelevant, so each candidate is pushed once and popped at most once.
