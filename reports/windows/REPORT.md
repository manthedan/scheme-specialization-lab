# Can a compiler derive a monotone deque?

[Method and limits](../../WINDOWS.md) · [Naive Scheme](../../windows/examples.scm) · [Plans and emitted code](plans.scm) · [All 220 scores](../../challenges/tiers/SCORES.md)

The search recovered a monotone deque for a moving maximum and a moving minimum. It found two mirror layouts for each. The compiler had order comparisons, dense array storage and a finite grammar for address arithmetic. No deque operations or existing stack optimizer were loaded.

## A window that grows with the input

The [third source](../../windows/examples.scm) takes a list and a runtime width. It counts complete windows at entry and folds each from scratch. Here the list is increasing and the width is half its length plus one. The same compiled code runs at every size. Ratios compare guest work, including persistent array charges. Compilation, wall time and integer bit costs are excluded.

| Items | Width | Original | Doubling | Generated | Doubling | Original / generated |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 16 | 9 | 5,452 | — | 8,220 | — | **0.66×** |
| 32 | 17 | 17,796 | 3.26× | 17,106 | 2.08× | **1.04×** |
| 64 | 33 | 63,604 | 3.57× | 34,290 | 2.00× | **1.85×** |
| 128 | 65 | 239,700 | 3.77× | 68,658 | 2.00× | **3.49×** |
| 256 | 129 | 929,812 | 3.88× | 137,394 | 2.00× | **6.77×** |
| 512 | 257 | 3,661,716 | 3.94× | 284,336 | 2.07× | **12.88×** |
| 1,024 | 513 | 14,532,244 | 3.97× | 568,752 | 2.00× | **25.55×** |

The smallest input loses to setup cost. Each item causes one write and at most a constant number of probes on average. The guest uses persistent radix arrays, so a probe or write can cost more as width increases.

## What the search produced

The live interval is `[l,u)`. Removing a record contracts the occupied interval by one cell. Writing a record extends it by one. Addresses in the table refer to the bounds at the time of each operation. Time and score describe earlier versus later addresses.

| Observation | Time | Score | Expire | Discard dominated | Write | Read best |
| --- | --- | --- | --- | --- | --- | --- |
| Maximum | `(<)` | `(>)` | `l` | `u-1` | `u` | `l` |
| Minimum | `(<)` | `(<)` | `l` | `u-1` | `u` | `l` |

Each access starts with 243 candidate tuples. This table counts certified combinations of order invariants and addresses. Zero means this search could not certify an implementation under the restriction.

| Observation | Full search | Single probe direction | No time order | No score order |
| --- | ---: | ---: | ---: | ---: |
| Maximum | 2 | 0 | 0 | 0 |
| Minimum | 2 | 0 | 0 | 0 |
| Shortest signed slice | 4 | 0 | 2 | 0 |

The shortest-slice search still succeeds without proving time order. Both filters compare prefix sums. Its four certificates describe two physical layouts, each with and without a time invariant.

## Watch both ends change on one input

At width three, `(9 7 2 5 4)` gives `(9 7 5)`. When 5 arrives, 9 expires and 2 can never win again. The remaining 7 beats 5. When 4 arrives, the array reuses the slot that held 9.

The guest machine recorded these physical reads (R) and writes (W). The two generated programs make mirror-image accesses.

| Layout | Accesses in execution order |
| --- | --- |
| First | `W0` `R0` `R0` `W1` `R0` `R1` `W2` `R0` `R0` `R1` `R2` `R1` `W2` `R1` `R1` `R2` `R2` `W0` `R2` |
| Mirror | `W2` `R2` `R2` `W1` `R2` `R1` `W0` `R2` `R2` `R1` `R0` `R1` `W0` `R1` `R1` `R0` `R0` `W2` `R0` |

## What changed in the 220

The four accepted sources had no plan in the [184-win run](../../challenges/tiers/before-windows.scm). The three extra window programs stay outside the score. The indexed column forces the synthesized layout when applicable. The selected column uses the integrated compiler's schedule.

| Program | n | Original | Indexed | Schedule | Selected | Ratio |
| --- | ---: | ---: | ---: | --- | ---: | ---: |
| [shortest-signed](../../challenges/tiers/hard.scm#L89) | 48 | 93,198 | 17,633 | ordered-region | 17,633 | 5.29× |
| [sliding-max](../../challenges/arena/beyond.scm#L59) | 64 | 7,633 | 38,559 | window-registers | 4,495 | 1.70× |
| [shortest-cover](../../challenges/arena/open.scm#L8) | 48 | 20,487 | 20,068 | ordered-region | 20,068 | 1.02× |
| [max-window-sum](../../challenges/arena/open.scm#L54) | 48 | 63,152 | — | rolling-fold | 4,609 | 13.70× |

The benchmark maximum has fixed width three. Its register version reuses two scalar values. The moving sum adds and subtracts endpoint values. Both shortest-slice programs use the two-ended layout on prefix sums. The signed version must handle negative increments.

## Array traffic at 4,096 items and width 2,049

These are completed primitive calls in the guest machine. We checked each result against a separate maximum over every complete slice. All four inputs use the same generated program.

| Input | Guest work | Reads | Writes | Array slots |
| --- | ---: | ---: | ---: | ---: |
| ascending | 2,275,248 | 10,238 | 4,096 | 2,049 |
| descending | 2,400,077 | 12,285 | 4,096 | 2,049 |
| ties | 2,275,248 | 10,238 | 4,096 | 2,049 |
| mixed | 2,595,573 | 14,297 | 4,096 | 2,049 |

## Verification

Across the four benchmark sources, three additional programs and four threshold variants, **6,010** source/input checks gave **16,232** executions of generated code including mirror layouts. The guest source and a separate evaluator agreed. Tests cover ties, signed and fractional values, repeated address reuse, empty inputs, every width from −1 through length + 1 on the runtime-width sample lists, and 7 rejected near misses.

Run `make windows-test` to reproduce this report and the saved code. Run `make tiers-test` to check all 220 measurements against the [benchmark history](../../reports/tiers/REPORT.md).
