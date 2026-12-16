# How a monotone stack emerged from a search over lists

[Run results and controls](reports/dominance/REPORT.md) ·
[Generated Scheme and proof data](reports/dominance/plans.scm) ·
[Full benchmark](reports/tiers/REPORT.md)

A [naive histogram solver](challenges/arena/beyond.scm#L9) starts a new
scan at every bar. Each scan remembers the lowest bar it has seen and
the width so far. It tries every rectangle. The [sum of slice
minima](challenges/tiers/hard.scm#L83) uses almost the same recursion
with a very different way of combining the answers.

We already knew how to write a monotone stack for these problems.
This time we removed that [handwritten rule](challenges/history/extrema.ss)
from the compiler and asked a smaller question. **Can a search over
ordinary list expressions derive the order, stopping condition and
updates for both programs?**

It did. The search selected the same three instructions for each.
One program must preserve how many starting positions are in each group.
The other can discard every starting position except the earliest.
[Disabling the order invariant](reports/dominance/REPORT.md#does-the-order-proof-matter)
increased work on the 128-bar histogram from 45,042 to 1,141,687.

## What we supplied

The compiler knows how to [extract a nested scan](lisp/derived/scans.ss),
transpose the computation to visit all active starts at each endpoint,
group equal keys, and defer a group's rewards while its membership and
key are stable. We supplied a finite language of order comparisons,
a family of summaries for affine rewards, a grammar of list expressions
and a cost rule. These are substantial design choices informed by the
two examples. This is a bounded synthesis experiment on known problems.

The search has no push, pop, stack, histogram or nearest-smaller
instruction. It gets no target output, timing feedback or hints about
which direction to order keys. A [fresh process](dominance/isolated.ss)
loads neither the old stack code nor the other frontier compiler,
general dispatcher or lesson library. A [source exporter](dominance/sources.ss)
writes the 220 Scheme terms in corpus order, without the surrounding
challenge metadata. Identifiers inside each term are ordinary source.
[Search](dominance/search.ss) runs before the measurement process loads
answers or costs. The new solver also runs in the regular compiler.

## First derive which histories matter

At each position the source launches a new scan. Let `h` be an older
scan's key, and `k` the key of the new scan after consuming the item.
The [order interpreter](lisp/derived/relations.ss) works over selectors
built from comparisons, conditionals, min and max. It treats a common
numeric expression of the input item as one opaque scalar. For a fixed
seed it computes a reachable set of comparisons with that seed.

For this language, three ranks realize every possible weak order of
old key, seed and incoming value, including all ties. The interpreter
evaluates each transition in these cases. It must prove that each
order class either leaves the old key distinct and unchanged or sends
it to the incoming group. A different destination or ambiguous class
causes a refusal. The capped histogram example yields the following facts.

| Relation | Effect on old group |
| --- | --- |
| `h < k` | Its key and membership stay the same |
| `h = k` | Its members join the incoming group |
| `h > k` | Its members join the incoming group |

A group whose key changes settles its past rewards first. For an unchanged
group we can defer accounting until it changes or the input ends. This
is possible because the reward for start `i` at endpoint `j` is affine in
age, `a(h) × (j − i) + b(h)`. The [emitter](lisp/derived/group-code.ss)
sums this expression over a time interval by using its mean age, or
takes the appropriate endpoint for a minimum or maximum.

Two scans with equal keys see identical future keys. Their age difference
is also invariant. The [sign analysis](lisp/derived/dominance.ss) checks
the direction of the reward over all possible future key signs. For
histogram area the objective includes zero. When the height is positive,
the oldest start gives the widest rectangle. When the height is negative,
zero already beats every rectangle with that height. The earliest start
therefore dominates all others, even for signed inputs.

Addition behaves differently. Dropping a duplicate would change the
sum. The compiler keeps a count for slice minima and also the sum of
starting positions if the reward depends on age. When neither age
dominates for an extremum, it keeps both endpoints.

## Then search for a representation

The [list synthesizer](lisp/derived/layout.ss) receives the transfer
table. It tries the three nonempty ways to constrain the comparison
between every earlier and later distinct key. Keys can be unrestricted,
strictly increasing or strictly decreasing. For each branch it enumerates
65 candidate expressions from this grammar, with at most two constructors.

```text
record     = old | new | both
collection = nil | rows | tail
           | recur(new) | recur(both)
           | cons(record, collection)
```

Here `old` is the first record, `new` the pending group and `both` their
combined summary when a join is legal. Recursion processes the tail.
The checker tags each record with a distinct token, compares the result
with the required multiset of keys and tokens, and checks output order.

Why can the checker use a symbolic tail of length zero or one? The grammar
can only pass the whole tail through, drop it, or delegate it to one
recursive call with the same contract. It cannot inspect a second cell.
A lost, duplicate or misclassified member has a single witness. For
ordering, the tail's internal order follows from the input invariant or
recursive contract. A violation across the constructed prefix and tail
needs just one tail member. This argument depends on the restricted grammar.

For a running minimum the only layout that passes the linear cost rule
has descending keys from the head. The search chose these expressions.

| Head relative to new key | Chosen expression | Effect |
| --- | --- | --- |
| Smaller | `(cons new rows)` | Return all existing records untouched under a new record |
| Equal | `(cons both tail)` | Combine the two records and return the tail |
| Larger | `(recur both)` | Combine, then continue on the tail |

This is a monotone stack. Each input creates at most one new record.
Each recursive step permanently removes one. There are at most `n`
such steps across the entire scan, plus the final traversal. Reversing
the selector to a running maximum reverses the inferred order.
With only the unordered invariant, a preserved head may have an affected
record behind it, so the search has to keep walking. Both versions are
executable, and both are checked against the source.

## Dominance without equal keys

[Increasing triplet](challenges/arena/open.scm#L68) illustrates a
different kind of forgetting. Its recursion either skips the next item
or takes it when it exceeds a threshold. Can a state with threshold
`x` replace one with threshold `y` when both need the same number of
further selections?

The [simulation solver](lisp/derived/simulation.ss) starts with every
order relation and repeatedly removes a relation if some move of the
second state cannot be matched by the first with related successors.
Skips preserve the pair. The witness `x = 1, y = 0, item = 1` rules out
`x > y`. The surviving relation is `x ≤ y`. That gives a minimum as the
merge operator for each remaining count. The triplet program compiles
to two registers, plus the initial threshold. Reversing the guard gives
a maximum. Equality-only guards leave incomparable keys and the compiler
declines the optimization.

## Reproduce it

```sh
make dominance-test
make tiers CHALLENGE=histogram
make tiers CHALLENGE=increasing-triplet
make reports
```

The [checks](dominance/check.ss) compare each saved plan with a fresh
derivation and run the selected and alternative programs against the
guest and a separate evaluator. They include signed and fractional
inputs, ties, values beyond the histogram seed, reversed comparisons,
and examples where one representative would be unsound. Reconstruction
checks consistency and the tests supply empirical evidence. There is
no machine-checked proof of the complete compiler.

The narrowest remaining assumption is that an old group either stays
put or joins the incoming group. A natural next experiment is to let
groups expire at one end of a time interval as well. Can the search
derive an efficient representation when oldest and newest records can
both disappear?

The [window experiment](WINDOWS.md) takes up that question. Searching
over dense array addresses produces two mirror layouts. The
[results](reports/windows/REPORT.md) include a control that forces
all operations to use the same end.
