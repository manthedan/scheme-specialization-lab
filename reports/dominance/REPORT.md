# Can a compiler derive a monotone stack?

[Method and limits](../../DOMINANCE.md) · [Serialized plans and generated Scheme](plans.scm) · [All 220 programs](../../challenges/tiers/SCORES.md)

The isolated solver accepted **3 of 220** Scheme programs. Two replace previously hand-coded schedules. One converts an earlier decline into a win. The full compiler runs other analyses as well.

## Shared inputs

All columns count guest work units. **Previous** comes from the [183-win snapshot](../../challenges/tiers/before-dominance.scm). **Unordered** removes the order invariant. **Both ages** keeps both endpoints when the solver proved one would do. A dash means the comparison does not apply or no plan existed. Ratios divide original work by selected work.

| Program | n | Original | Previous | Unordered | Both ages | Selected | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [slice-minima](../../challenges/tiers/hard.scm#L83) | 48 | 68,522 | 17,095 | 166,567 | — | **16,402** | 4.2× |
| [histogram](../../challenges/arena/beyond.scm#L9) | 48 | 109,634 | 17,575 | 167,047 | 19,858 | **16,882** | 6.5× |
| [increasing-triplet](../../challenges/arena/open.scm#L68) | 18 | 1,603 | — | — | — | **219** | 7.3× |

## What the search returned

The search considers 65 list expressions per branch per layout. These are the actual selected instructions for each layout. Comparisons are between the existing head key and the incoming key. Both slice programs produced identical instructions.

| Allowed earlier vs later keys | Bound | Head smaller | Equal | Head larger |
| --- | --- | --- | --- | --- |
| `(< >)` | rescan | `(cons old (recur new))` | `(recur both)` | `(recur both)` |
| `(<)` | rescan | `(cons old (recur new))` | `(recur both)` | `(recur both)` |
| `(>)` | linear | `(cons new rows)` | `(cons both tail)` | `(recur both)` |

In the linear row, `(cons new rows)` returns the entire old list under one new record. `(recur both)` merges the head into the pending group and processes the tail. Each recursive step permanently removes one record. Equality can merge and immediately return.

| Program | Observation kept | Order or simulation relation |
| --- | --- | --- |
| slice-minima | count | `(>)` |
| histogram | earliest | `(>)` |
| increasing-triplet | min | `(< =)` |

## Does the order proof matter?

Increasing inputs keep many different minima alive. Decreasing inputs force the triplet search to exhaust the input. We checked answers with the independent memoized evaluator.

| Program | Schedule | n = 32 | 64 | 128 | Last doubling |
| --- | --- | ---: | ---: | ---: | ---: |
| slice-minima | Unordered | 76,247 | 291,703 | 1,140,407 | 3.91× |
| slice-minima | Selected | 10,930 | 21,874 | 43,762 | 2.00× |
| histogram | Unordered | 76,567 | 292,343 | 1,141,687 | 3.91× |
| histogram | Selected | 11,250 | 22,514 | 45,042 | 2.00× |
| increasing-triplet | Selected | 2,859 | 5,707 | 11,403 | 2.00× |

## Larger inputs

These answers use closed forms. On increasing input the triplet scan stops after three values. Reversed and constant inputs expose the full scan cost.

| Program | Input | n = 1,024 | 2,048 | 4,096 |
| --- | --- | ---: | ---: | ---: |
| slice-minima | increasing | 350,194 | 700,402 | 1,400,818 |
| slice-minima | decreasing | 321,550 | 643,086 | 1,286,158 |
| slice-minima | constant | 296,998 | 593,958 | 1,187,878 |
| histogram | increasing | 360,434 | 720,882 | 1,441,778 |
| histogram | decreasing | 331,790 | 663,566 | 1,327,118 |
| histogram | constant | 307,238 | 614,438 | 1,228,838 |
| increasing-triplet | increasing | 219 | 219 | 219 |
| increasing-triplet | decreasing | 91,147 | 182,283 | 364,555 |
| increasing-triplet | constant | 91,147 | 182,283 | 364,555 |

## Independent checks

The three benchmark programs and 7 additional variants ran on 1,371 inputs each. We checked 13,710 source/input pairs against the original guest and a separate interpreter, then checked **32,904 generated executions** including alternative layouts. All 7 unsupported variations were declined.

| Additional program | Inferred layout or merge | Summary or simulation |
| --- | --- | --- |
| sum-squares | `(>)` | `count` |
| sum-weighted-max | `(<)` | `moments` |
| signed-reward | `(<)` | `bounds` |
| opposite-age | `(>)` | `latest` |
| decreasing | `max` | `(= >)` |
| nondecreasing | `min` | `(< =)` |
| one-step | `min` | `(< =)` |

Run `make dominance-test` to repeat the search in a clean process, execute the emitted code and compare this report and the saved plans byte for byte. Work excludes search, compilation, elapsed time and integer bit costs.
