# Can an abstract interpreter improve its own proofs?

**Yes, in two different senses.** The lab analyzed its own fixed-point
loop and wrote a solver that finished a proof under a budget the original
exceeded. It also learned a relationship between two independent readers
that separate reachability sets cannot express.

The question was whether any string, of any length, can make **both**
of two regexes accept. The first accepts runs of `a` whose length is a
multiple of 14. The second accepts one `a` followed by any number of
blocks of 16. Change the initial one to two and the answer flips.

| Accepted lengths, with i and j nonnegative | Original at 1M | Generated solver at 1M | Independent check |
| --- | --- | --- | --- |
| 14i and 16j + 1 | Unknown | Disjoint | Closed set of 113 states excludes every accepting pair |
| 14i and 16j + 2 | Unknown | Overlap | Both interpreters accept 98 copies of `a` |

For the second pair, 14 × 7 = 16 × 6 + 2. A breadth-first search of
the reachable states extracts that shortest witness **after** the decision.
The solver sees numbered transitions. The benchmark spells out each
block in literal characters. It supplies no arithmetic about periods.

```sh
make meta       # run both proofs, compare algorithms and resume a live switch
make meta-test  # also test every three-state relation and every starting set
make meta-repl  # load the experiment for interactive use
```

## The loop the lab rewrote

The [lab's existing Scheme analyzer](lisp/research/analyze.scm) interprets
instructions that transform sets of possible states. An `either` joins
two paths. A `repeat` represents any finite number of iterations. Its
essential loop keeps scanning all the possibilities until nothing changes.

```scheme
(rec close (known)
  (let ((more (bits-or known (run (car (cdr op)) known))))
    (if (= more known) known (close more))))
```

1. **Expose the computation.** The [staging pass](lisp/meta/stage.ss)
   recovers annotations from the instruction interpreter after erasure.
   The compiler generator made by specializing Mix with itself compiles
   the instruction table for the baseline. Separately, the lab's
   [specialization driver](meta-lab.ss) reduces the analyzer with the
   table and block known, leaving its starting set unknown.
2. **Analyze the analyzer.** A [second abstract interpreter](lisp/meta/infer.scm)
   runs in the guest Scheme machine. It reads the remaining bindings,
   abstracts each bit test by its index and tracks which input facts can
   contribute to each union. A separate [checker](lisp/meta/proof.ss)
   walks the bindings backward. It checks the loop guard, recursive call,
   preservation of the input and the contribution of every bit.
3. **Change the algorithm.** For this grammar the check establishes
   `F(S) = S ∪ ⋃ { R[i] | i ∈ S }` for every possible input set S.
   The [generated guest program](lisp/meta/solver.ss) stores the rows
   R in an array. It takes one pending fact, adds that row's consequences,
   and queues only new facts. Every fact is processed at most once.
   When the queue empties, every consequence has been considered. Every
   addition follows from the seed, so the result is the least fixed point.

The optimization is supplied by a human-written transformation whose
preconditions the lab establishes from code. It covers a single pure
union loop with constant contributions guarded by input bits. A second
transfer on a dynamic intermediate result already leaves this grammar.
The pass declines unsupported code. There is no guest primitive for
reachability, and the transformation has no regex or clock cases.

Compare `out/analyzer-before.scm` with `out/analyzer-after.scm` after
the demo. The first file still contains the scan. The second contains
the generated worklist and the table inferred from that scan.

## Where the improvement comes from

The [full product](lisp/meta/languages.ss) has 15 × 17 = 255 states.
Both readers process the same character from right to left. The alphabet
is partitioned at the literals of **both** readers. Arbitrary paths cover
all strings because reversing a string is a bijection. The disjointness
checker tests the initial state, closure under each character class and
exclusion of all jointly accepting pairs on the original product.

| Experiment on the disjoint pair | Guest work units |
| --- | ---: |
| Original analyzer with compiled instruction transfer, cap lifted | 1,889,773 |
| Fully specialized scan, before the worklist rewrite | 2,365,666 |
| Guest analysis of the specialized scan | 614,961 |
| Generated worklist, including table construction | 21,675 |
| **Analysis and worklist combined** | **636,636** |
| Two levels of analysis and the restricted forward solve | 951,113 |

We chose one million units to illustrate the crossover. Exhaustion
returns no partial answer. With the cap lifted all three implementations
compute the identical 113-state set. The original can solve this problem
given enough work.

**The meter counts guest execution.** One unit buys one machine transition,
with additional charges for the lab's metered bitmap and collection
operations. A primitive can cross the cap atomically, in which case its
answer is discarded. Host specialization, code generation, proof checking,
partition discovery, regex compilation and witness extraction sit outside
the guest meter. Elapsed time is measured separately.

The [driver](meta.ss) also times the analyzer after the regex product is
available. In one Chez 10.0.0 run, including host setup, the original took
37 ms and the newly optimized version took 135 ms. A repeat using the
learned proof took 0.60 ms. A separate batch built each closure once and
queried 12 distinct singleton seeds. All answers agreed. The original
took 401 ms and the optimized batch took 137 ms including setup. Timings
vary. The one-off query is a real case where optimizing costs more.

### Asking the analyzer about itself

Which of the analyzer's intermediate facts could ever change a requested
output? [Transpose the inferred dependencies](lisp/meta/analysis.ss) and
run the very same analyzer backward from the goal. The optimizer now
rewrites this second invocation too. Only 112 of the 255 fact bits survive.
The checker verifies that no discarded bit can feed a retained one.
Consequently the restricted forward computation gives the exact requested
answer, even though its full set can differ.

The first inference leaves **385,039** units in the budget. On the
disjoint pair the original solver needs **984,695** just to answer the
backward question. The improved solver uses **336,152** units
for its own optimization, the backward answer and the final restricted
forward solve. Both backward answers agree when we lift the cap.

Including the first inference, the two levels cost 951,113 units for the
disjoint pair and 964,713 for the overlapping pair. The extra analysis
costs more here than simply running the first worklist. This is a bounded
example of self-application. The host still proposes rewrites, links
programs and checks certificates.

## A proof that needs no product

Run each reader in isolation to completion. Both can reach acceptance.
Those two facts forget whether the readers saw **the same string**.
Extra iterations cannot restore that relationship.

The [synchronization learner](lisp/meta/sync.ss) starts with one label
per state across the two disjoint tables. It equates the two initial
states. Whenever it equates two states, it also equates their successors
for each common character class. Each successful merge reduces the number
of labels. This constructs a shared quotient using the individual tables.

For the first pair it discovers exactly three labels. Here are the
actual transitions, with names added after inspecting the result.

| Shared label | Read `a` | Read anything else | Whose accepting states occur here? |
| --- | --- | --- | --- |
| 0 · Even length, including the start | 1 | 2 | Left only |
| 1 · Odd length | 0 | 2 | Right only |
| 2 · Saw a different character | 2 | 2 | Neither |

The checker verifies that the initial labels coincide and every
character preserves equal labels. The optimized analyzer computes which
labels are reachable. No reachable label contains an accepting state from
each reader. By induction on the input, the two readers can never agree
to accept. The labels are in `out/shared-labels.scm`.

| Reader sizes | Possible pairs avoided | Learned labels | Guest work on the quotient |
| --- | ---: | ---: | ---: |
| 15 and 17 | 255 | 3 | 4,729 |
| 47 and 53 | 2,491 | 3 | 4,729 |

The larger pair uses lengths 46i and 52j + 1. For lengths 3i and 6j + 1,
the tests find four labels, one per phase plus a sink. The two examples
in the table have different host costs. Learning and checking the labels
still require reading the original machines. The demo runs both cases
before building any product. This technique searches one family of
relational domains.
It sometimes loses precision. For `(a|b)*` and `c` it returns unknown.
The full product proves disjointness. Only a checked witness establishes
overlap.

## Change the running analyzer

The [live experiment](lisp/meta/live.ss) starts the original analyzer on
a different problem. Two clocks tick together or pause. Each state has
two interchangeable replicas. After two rounds the interpreter catches
the running loop with six known bits and two still pending.

The [representation learner](lisp/meta/domain.ss) starts by grouping
bits that agree on the two live masks. Whenever the image of a group
cuts through another group, it splits that group. At stability both
masks and every group image are exact unions of groups. Union preserves
this property, so the representation suffices for every remaining round.

The running solver switches from **256 bits to 65 groups**, retaining
the caller's continuation and the unfinished work. It checkpoints that
state to `out/meta.img`. A [fresh process](replay-meta.ss) resumes and
decodes all 128 reachable states. The original took 1,140,884 units.
The live run took 661,251 including the two old rounds and guest inference.

## Try your own pair

Paste this into `make meta-repl`.

```scheme
(define e (common-language "ab|xyz" "a."))
(define r (cold-analysis (intersection-machine e) (intersection-block e)
                         (intersection-seed e) 1000000))
(attempt-status r)                       ; done
(common-witness e (attempt-value r))     ; "ab"

(define left (regex-plan-finite (compile-regex "(aa)*")))
(define right (regex-plan-finite (compile-regex "a(aa)*")))
(define cert (separate-readers left right 1000000))
(verified-separation? left right cert)   ; #t
```

The [regex interpreter](lisp/regex/matcher.scm) itself is ordinary
recursive Scheme. The compiler tries both choices of static argument.
It infers which recursive calls keep the list cursor and which consume
one character. [The regex walkthrough](REGEX.md) explains the remaining
restrictions and how the lab gets from backtracking to finite tables.

[Tests](test-meta.ss) exercise all 512 relations on three points with
all eight seeds, plus eight nondeterministic cases. They also cover
all 64 seed and goal combinations on a branching example, handoffs with
pending callers, exact budget boundaries, forged certificates and the
case where the relational shortcut must decline.
