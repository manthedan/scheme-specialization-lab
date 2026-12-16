# Teach on 20 programs, disconnect the model, try 80 more

**65 of 80 new programs passed.** The original compiler had no plan for
any of them. After development, the only inputs to the compiler were
plain recursive Scheme definitions. No model saw a test program before
scoring, repaired a failed plan, or supplied a solution during the run.

I wrote the generator as well as the compiler extension. The instances
were unseen, the grammar was known, and the first two groups sample
the same families as the development set. This measures transfer within
a family of binary decision programs. It gives no estimate of performance
on arbitrary Scheme, unrelated coding challenges, or an LLM coding benchmark.

[Inspect every source, result and work count](challenges/transfer/first/SCORES.md)
· [Read the protocol fixed before the draw](challenges/transfer/PROTOCOL.md)
· [Inspect the compiler pass](lisp/branches/transfer.ss)

| Test group | What was new | Prior plans | Wins | Median original / generated work |
| --- | --- | ---: | ---: | ---: |
| Extrema | New best and worst scores over register histories | 0 | 20/20 | 50.61× |
| Totals | New polynomial scores and control transitions | 0 | 20/20 | 5.12× |
| Combined | Control-dependent extrema, a combination absent from development | 0 | 20/20 | 11.93× |
| Stretch | Includes shears, state products and quadratic objectives | 0 | 5/20 | 1.00× |
| **All held out** | | **0** | **65/80** | **9.62×** |

The ratios use ten-item executions on the guest machine, assigning 1×
to declines because the original would run. Median improvement across
the 65 wins alone was **12.83×**. Every win also used less work on the
eight-item input. These are work ratios. They exclude compiler setup.

**One follow-up replication.** After recording the first score, I ran
`make transfer-fresh` once with the identical compiler manifest and a
[second seed](challenges/transfer/replication/seed.txt). The result was
[62 wins out of 80](challenges/transfer/replication/SCORES.md), with 20/20
again in each of the first three groups and 2/20 in stretch. The all-case
median work ratio was 8.72×. The primary score above uses only the first
draw.

**The external check is sobering.** Rerunning the 100 and 40 older
challenges reproduced the two original results files exactly. The pass
solved **0 of the 27** earlier misses. Those include unrelated problems
such as tree traversals, nearest-neighbor queries and sliding windows.
A fresh sample from a known grammar tests a different claim from transfer
to independently written algorithms.

## Run it

From the project root, with Python 3, GNU Make and Chez Scheme installed,

```sh
make transfer-train    # reproduce the 20 development cases
make transfer          # check the freeze and reproduce the recorded run
make transfer-fresh    # draw another seed with the current compiler
make transfer-test     # test rejection, fallback and corrupted proofs
```

For a separate audit, run `chezscheme --script audit-transfer.ss` after
`make transfer`. This loads the guest machine and saved programs, with
no compiler loaded. All scripts evaluate trusted, locally generated code.

The [driver](challenges/transfer/experiment.py) hashed the generator,
scoring logic, protocol and compiler [before drawing a seed](challenges/transfer/first/frozen.sha256).
It saved [that seed](challenges/transfer/first/seed.txt) before generating
the 80 programs. The training source was already fixed. Duplicate source
shapes after removing integer literals and worker names were excluded
across both sets. This syntactic check does allow programs with equivalent
semantics. No difficulty or compiler success filter was used.

One command generated and scored both sets, each in a separate Chez
process. The driver rechecked the hashes afterward. The first replay
reproduced every source, decision and metered count byte for byte.
The hashes support reproducibility. They do not provide independent
attestation about who designed the benchmark.

Generated files are in `out/transfer/`. In particular, `test-programs.scm`
contains each successful plan's number, inferred observations and executable
guest program. `make transfer-fresh` writes to a separate `fresh/` directory.
The [strict replay](challenges/history/pinned.sh) uses patch to restore
the archived compiler in a temporary directory and checks the original
hashes. Use the fresh target to exercise the current compiler. Run `make arena-test extra-test` to repeat
the separate archive check and compare `out/arena.scm` and `out/extra.scm`
against the [first](challenges/arena-baseline.scm) and
[second](challenges/extra-baseline.scm) baselines.

## What the AI taught the compiler

The 20 [development programs](challenges/transfer/first/train.scm)
consisted of ten min/max searches without a control register and ten
sums with one. All 20 now pass. Development meant writing reusable
Scheme analysis and code generation using those examples. There was no
fitting of neural weights. The code lives in the regular
[`discover` path](lisp/structural/discover.ss), after the existing passes.
It never consults a program ID, label, input sample or expected answer.

Each worker consumes a list. For every item it tries two simultaneous
updates to a small set of registers and recursively explores both
choices. At the end, it scores the final registers. The enclosing
operator takes a sum, minimum or maximum over all histories.

* **Joint extrema.** The question might concern the largest value of
  `a − b`. Taking the largest `a` and smallest `b` independently is
  unsound. They might belong to different histories. Instead, start with
  the actual expression and substitute each branch's updates into it.
  When the result is `k × f(registers) + b(item)` with positive constant
  k, the old extremum of f suffices. A negative direction gets its own
  slot. Repeat for every new observation until the set closes.
* **Control partitions and conditional moments.** Discover registers
  used in branch tests and follow their reachable constant tuples.
  Histories in different modes can have different legal next steps.
  For totals, store sums of the demanded monomials in each mode, including
  counts when needed. Substituting the assignments into a polynomial
  yields a sum of old moments weighted by functions of the new item.
  Multiplicity matters even for identical paths.

The [partitioning step](lisp/branches/partition.ss) works with either
aggregation. The combined group tests that composition without any
examples of it in the 20. For each proposal, a checker rebuilds the
equations from the source and verifies the readout, each incoming edge,
the polynomial identities and admissible weights. The reader, polynomial
arithmetic, lowering and runtime are trusted. This is a certificate for
the abstract update, short of a formally verified compiler.

## Two discoveries worth inspecting

[Case 41](challenges/transfer/first/test.scm#L42) has three control states.
Depending on the phase, the final objective is `a − 1`, `a + b` or `a`.
The solver derived **18 slots**. It tracks both directions of a, b and
a + b in each phase. At ten items, work fell from **247,583 to 32,896**.
At 32, 64 and 128 items one sweep cost 106,702, 214,294 and 429,478.
The original branches twice per item, which would mean 2¹²⁸ terminal
histories at the last size. The original was only measured at small sizes.

[Case 63](challenges/transfer/first/test.scm#L64) looks different. One
choice leaves three registers alone. The other makes these assignments.

```text
a' = 2a − v
b' = 2b − (v + 1)
c' = 2c − v
```

The final objective is the largest `a − b`, and a and b start equal.
Subtracting the updates eliminates both the input and c. Just one slot
survives. Its update is `d ← max(d, 2d + 1)`, starting at zero. The answer
depends only on length. This explains why input diversity alone can
overstate the diversity of tasks.

To inspect either plan in `make explore`,

```scheme
(define tests (read-one "challenges/transfer/first/test.scm"))
(define (inspect id)
  (let ([p (discover (cadr (list-ref tests (- id 1))))])
    (pretty-print (plan-report p))
    (pretty-print (plan-program p))))
(inspect 63)
```

## How the scores could have failed

The [scorer](challenges/transfer/score.ss) compares both guest programs to
the original source evaluated directly by Chez. It uses the 40 lists of
length 0 through 3 over −1, 0, 1, four additional edge cases including a
fraction, and the two shared samples of lengths 8 and 10. A certificate
failure, disagreement, old plan, slow execution at ten items or growth
miss earns no new win. Non-integer inputs take the original path.
The [follow-up audit](audit-transfer.ss) ran the serialized winners on
32 further inputs each. All **2,080 comparisons** agreed. Cases 4, 5 and
63 showed no variation across 24 different length-12 inputs. This audit
was separate from the frozen score.

For large inputs the original is prohibitively expensive. The growth
check measures the generated program at 32, 64 and 128 items on two
periodic signals. Each doubling must cost at most 2.3× as much. The
largest observed ratio was 2.048×. For a fixed accepted program the
generated loop uses a fixed tuple and performs one update per input, so
the operation count is linear under unit-cost arithmetic. Exact integers
can grow, and bit complexity can be higher.

A single local timing sample among the wins gave medians of 156 µs for
discovery and emission, 6,798 µs for the original and 640 µs for the
generated program. All 65 were faster in that sample even adding setup.
The timings include guest execution and metering. They exclude the cost
of designing the compiler and do not compare native code speeds.

**Fifteen declines are part of the result.** Nine hit the 32-observation
limit. Six needed a direction involving both the incoming item and a
register. The latter suggests a next experiment. Split on the sign of
an item-dependent multiplier and check whether finitely many directions
suffice within each region. The original holdout is now public to the
developer. Testing that hypothesis needs a fresh draw.
