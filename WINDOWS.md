# How a moving maximum became a monotone deque

[Measurements and controls](reports/windows/REPORT.md) ·
[Three naive Scheme programs](windows/examples.scm) ·
[Saved plans and generated code](reports/windows/plans.scm) ·
[All 220 results](reports/tiers/REPORT.md)

Take the maximum of every three consecutive numbers in **9, 7, 2, 5, 4**.
The answers are **9, 7, 5**. Look at what happens when **5** arrives.

* **9** is too old. It has left the window.
* **2** is still in the window. But every future window that contains
  this 2 also contains the newer 5. We can forget 2 immediately.
* **7** still wins. Keep 5 as well, because it will outlive 7.

The two reasons for forgetting point in opposite directions. The search
found an arrangement where each deletion touches just one array cell.
The [machine trace](reports/windows/REPORT.md#watch-both-ends-change-on-one-input)
shows both arrangements running on this example.

## What went in

The [runtime-width program](windows/examples.scm#L24) counts complete
windows once and recomputes every maximum from scratch. Its inner loop is

```scheme
(define (fold-window xs w)
  (if (= w 1) (car xs)
      (max (car xs) (fold-window (cdr xs) (- w 1)))))
```

It never names an array, a candidate or an eviction rule. With 1,024
increasing items and width 513, it used **14,532,244** guest work units.
The generated program used **568,752**. The same generated program lost
on 16 items at width nine. [See the full sweep](reports/windows/REPORT.md#a-window-that-grows-with-the-input).

We supplied a [front end for overlapping scans](lisp/derived/range-equations.ss),
the idea of processing candidates as new items arrive, and a sequence of
obligations. Retire records that are finished, eliminate records the
incoming item can replace, insert that item, and answer any query.
We also supplied the idea of a dense interval of array addresses,
pairwise order hypotheses, and a loop that removes matching records
until a probe fails. **These choices substantially constrain the search.**
In particular, keeping the interval dense without moving survivors
strongly favors edits at its boundaries.

The [solver](lisp/derived/addresses.ss) has no deque operations, designated
ends, predetermined order directions or table of answers by problem. It
must find a discard predicate, an invariant and a legal address and bound
update for every operation. The [isolated process](windows/isolated.ss)
also excludes the [stack solver](DOMINANCE.md), general optimizer, lesson
library, examples with expected answers and benchmark harness. It sees
the Scheme definitions including their identifiers. The [exporter](dominance/sources.ss)
strips the surrounding problem labels, targets and input generators.
[Discovery](windows/search.ss) finishes before testing or scoring starts.

## Deriving the discard rule

For a moving maximum the newer item stays in the window at least as long
as the older one. Write `f` for the binary selector extracted from the
fold. For each possible order of old value `x` and new value `y`, try
deleting `x`. The result must be unchanged both alone and in the presence
of any additional value `q`.

```text
f(x,y)        = y
f(f(x,q),y)   = f(y,q)    for every q
```

The [order interpreter](lisp/derived/relations.ss) considers every assignment
of three ranks to these three values, including ties. That covers all weak
orders because this part of the language can only compare and select.
The front end separately checks that the selector behaves like min or max.
The search recovers `x ≤ y` for maximum and `x ≥ y` for minimum. In both
cases equal values keep the later occurrence. Each surviving pair now has
distinct scores and times.

## Deriving the addresses

Suppose occupied integer addresses are exactly `[l,u)`. For each read,
deletion or insertion, enumerate

```text
address = a*l + b*u + c
next bounds = (l + dl, u + du)
a, b, c, dl, du each range over {-1, 0, 1}
```

That gives **243 tuples per operation**. A read must stay inside the
interval and leave the bounds alone. An insertion must add just its
address, and a deletion must remove just its address. Every other record
stays in place. Translating the interval requires `a + b = 1`. The
remaining bounds are affine in its length, so the solver checks the
smallest legal length and the sign of each slope. This includes insertion
into an empty interval.

The search separately tries increasing, decreasing and unconstrained
order for time and score. To justify stopping a filter it asks whether
**any other matching record implies that the probed record also matches**.
For a read it checks that the probed value beats every other one. For
insertion the incoming time and all surviving scores must preserve the
chosen orders. One solution for maximum is

| Obligation | Address | Change |
| --- | --- | --- |
| Expired time | `l` | Increase `l` by one for each removal |
| Dominated score | `u − 1` | Decrease `u` by one for each removal |
| Insert new record | `u` | Increase `u` by one |
| Return maximum | `l` | Leave both bounds alone |

Time increases and score decreases with address. Reversing both orders
and reflecting the addresses works too. This is a monotone deque.
For minimum, the time direction can stay the same while the score order
reverses. The [code generator](lisp/derived/window-code.ss) translates
the chosen edits into guest Scheme. It reuses physical addresses modulo
the width, so a valid window of width `k` needs only `k` array slots.

Forcing every operation to use one side leaves **zero** solutions for
moving maximum and minimum. Dropping either order invariant also leaves
zero. These are limits of this search grammar. The controls make no
claim about all possible implementations.

## A different reason to retire a record

[Shortest signed slice](challenges/tiers/hard.scm#L89) launches a search
from every start and asks how soon its sum reaches seven. Let `P[i]`
be the sum of the first `i` items. For endpoint `j`, a start `i` succeeds
when `P[i] ≤ P[j] − 7`. Two facts matter even when the numbers are negative.

1. Once a start succeeds, record its distance and retire it. Any later
   success from that start would be longer.
2. If a newer start has a smaller or equal prefix sum, it succeeds
   whenever the older start would succeed, and gives a shorter distance.

The front end supplies the change from starts to endpoints. The same
solver checks the second implication for every future cutoff. It infers
opposite access directions again. Here **both filters use score**. The
search still works if it cannot assume time order, even though the
generated program needs timestamps to compute distances. There are
at most `n + 1` prefix records including the initial zero.

## What the benchmark counts

The [four new wins](reports/windows/REPORT.md#what-changed-in-the-220)
bring the total from **184 to 188 of 220**. Both shortest-slice programs
use the synthesized layout. The other two illustrate why the compiler
also needs cheaper alternatives.

* The original [sliding maximum](challenges/arena/beyond.scm#L59) has
  width **three**. It was already linear. Forcing the indexed layout
  costs 38,559 units against 7,633 originally. The compiler keeps two
  scalar values instead and uses 4,495. We chose the static cutoff of
  four for [register reuse](lisp/derived/windows.ss).
* The [moving sum](challenges/arena/open.scm#L54) uses addition. The
  compiler subtracts the outgoing value and adds the incoming one.
  This separate rule cuts work from 63,152 to 4,609.

The three extra Scheme programs stay outside the score. For the counted
source with `1 ≤ k ≤ n`, a direct scan costs Θ(n + (n − k + 1)k).
This is quadratic when the width is about half the input. The generated
code writes each item once and removes it at most once. Each of the two
filters can have at most one unsuccessful probe per item, and each answer
takes one read. This gives **at most 4n logical reads and n writes**.
The [persistent radix-16 array](lisp/collections.ss) charges for paths
and copied nodes, giving O(n (1 + log₁₆ k)) metered work in this model.
Array capacity excludes input, output and continuation storage. Work
counts exclude compilation, elapsed time and integer bit costs.

## Reproduce it

```sh
make windows-test
make tiers CHALLENGE=shortest-signed
make tiers-test
make reports
```

The [checks](windows/check.ss) run each certified layout against the
original guest program and a separate evaluator. Moving extrema also
have a direct slice oracle. The [integration check](windows/integrated.ss)
requires normal discovery to produce the same plans and reject altered
evidence or code. These checks complement the local order and address
arguments. They do not prove correctness of the entire compiler.

The current input language covers specific recursive scan forms over
exact numbers, including guarded lookahead and counted windows. Runtime
widths are integers. Nonpositive and oversized widths give no windows.
This experiment leaves open a harder question. Can the compiler derive
the active-candidate computation itself from the recursive equations?

The [follow-up experiment](LIFETIMES.md) found a way to bypass that
representation for moving extrema. It derives which intervals each item
can affect and settles them together. [Compare the two programs](reports/lifetime/REPORT.md#one-traversal-for-histogram-area-slice-minima-and-moving-extrema).
