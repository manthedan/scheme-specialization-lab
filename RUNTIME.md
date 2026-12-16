# Can an interpreter learn a formula from two calls?

A running Scheme program reaches four calls with the **same remaining
list** and four **different starting states**. Its first two calls return
640 and 128. Before the third starts, the interpreter has compiled a
function that gives the answer for every state satisfying a checked
invariant, including states that never occurred in the run.

| Starting state (a, b) | Initial features (a², 1) | Answer | How the interpreter got it |
|---|---|---:|---|
| (6, 6) | (36, 1) | 640 | Ran a generated loop |
| (2, 2) | (4, 1) | 128 | Ran the loop again |
| (4, 4) | (16, 1) | 320 | Executed the learned formula |
| (0, 0) | (0, 1) | 64 | Executed the learned formula |
| (37, 37) | (1369, 1) | 21,968 | Loaded that function in a fresh process |

The first four answers sum to 1,152. The last row is a separate test.
Two observations suffice because a symbolic proof has already restricted
the possible answers to **αa² + β**. The run supplies α and β.

## Reproduce it

Use Chez Scheme and GNU Make as in the [quick start](README.md#quick-start).

```sh
make runtime        # print a proof, learned code, costs and controls
make runtime-test   # differential tests, negative cases and fresh-process replay
make runtime-repl   # Scheme prompt with the examples loaded
```

At the prompt, inspect the first example or point the same driver at another
[branching Scheme program](BRANCHES.md).

```scheme
(define r (live-run coupled-walk '(1 2 1 1 1 1) 'adaptive))
(live-result-value r)                 ; 1152
(pretty-print (live-result-reports r))
(pretty-print (live-result-residual r))
; (lambda (x) (+ '64 (* (car x) (* (car x) '16))))
(live-result-switches r)              ; 2 loop executions
(live-result-inferred r)              ; 2 answers from the compiled formula
(live-result-builds (live-run coupled-walk '(1 2 1 1 1 1) 'static)) ; 0
(live-result-reports (live-run calibrated-walk '(-2 3 1 1) 'adaptive))
```

The displayed residual is the last compiled **body with its tuple argument**.
The driver checks its version, state and suffix before dispatch. Calling
that diagnostic lambda separately assumes those same preconditions.

## The first change of algorithm happens inside recursion

[The original program](examples/coupled-walk.scm) sums the final square of
one position over both signs of every incoming number. It explores all
2ⁿ sign histories. For each input x, write d = a − b. Each child receives

```text
a' = a + d² + sign · x
b' = b + xd + sign · x
```

At the root, a = 1 and b = 0. Pulling a² back through these nonlinear
updates introduces higher and higher powers. The lab's bounded global
[moment analysis](lisp/branches/sums.ss) cannot close this system.

Now let the interpreter execute the first two items, 1 and 2. On the
first path it goes from (1, 0) to (3, 2) to (6, 6). The original caller
still has additions and sibling calls pending. The interpreter asks which
relations through this *live point* will hold for **all future items
and both choices of sign**. Here the answer is visible by subtraction.

```text
d' = d(1 + d − x)
```

Once d = 0, it stays zero. Inside that region the two successors of a
are just a + x and a − x. Their squares sum to 2a² + 2x². Summing over
all current paths gives a two-variable loop, with E the sum of squares
and N the number of paths.

```text
(E, N) starts at (a², 1)
(E, N) ← (2E + 2x²N, 2N)
return E
```

The [runtime driver](lisp/runtime/execute.ss) puts this loop in the
guest machine's evaluation slot with the **original continuation**.
The pending sums and siblings are untouched. The next call may reuse
the proof with a fresh initial E and N if its state passes the guard.

### How the analyzer finds the relation

The [affine analysis](lisp/runtime/invariants.ss) knows neither the
variable names nor the formula for d. It receives a parsed model and
the current scalar tuple p. It never receives the remaining list.

1. Start with the point p. Represent a candidate affine space as p plus
   a span of directions. Exact row reduction chooses coordinates z,
   a projection π and a reconstruction R(z).
2. Substitute R(z) into each simultaneous branch update F, with the
   incoming item x symbolic. Expand F(R(z), x) − p. Every monomial has
   a vector of coefficients across the coordinates. Add these vectors
   to the span and repeat while its dimension increases. Consider every
   conditional arm, even one the runtime has never taken.
3. Project the updates and terminal score onto the surviving coordinates.
   Ask the existing moment analysis to find a finite basis of observable
   polynomials and a linear transfer for each item case.
4. Check the candidate by substitution. Require R(πp) = p, πR(z) = z
   and F(R(z), x) = R(πF(R(z), x)) on every branch. Independently
   check the projected initial values, readout and transfer identities
   with `verify-moments`. Failed checks leave the caller interpreting.

With d scalar arguments, the span can gain at most d independent directions.
The default controller allows 16 probes and 32 moments, in addition to
the branch reader's polynomial limits. It remembers failed spaces and
keeps successful versions available after the probe budget runs out.

A [second program](examples/calibrated-walk.scm) adjusts a gain k by
the current prediction error. With prefix (0, 1) the same analysis finds
k = 3 and a = 3b. With (−2, 3) it finds k = 5 and a = 5b. The coefficient
of x²N in the generated loop changes from 18 to 50. No list of candidate
gains, equality tests or trigger prefixes is supplied to the optimizer.

## The second change comes from answers the program needed anyway

Every checked transfer has the form **m′ = T(x)m**. Tests deciding which
transfer to use depend only on the item and constants. For a fixed suffix
w, composing the transfers and reading the first slot gives a linear
functional L(w) on the initial feature vector m. In the example,
m = (a², 1). For four remaining
ones the two real calls give

```text
36α + β = 640
 4α + β = 128
      α = 16, β = 64
```

For a basis of size k, the interpreter retains at most k independent
rows of (m, answer) for one version and one immutable suffix. Before
full rank, reducing (m′, 0) against those rows can already determine an
answer if m′ lies in their span. Otherwise it runs the loop and records
the result only after every item guard succeeded. No training queries
are issued. When the rows reach full rank, the last column of the
reduced system gives the coefficients of the functional.

At this point **self-application participates in the running program**.
The lab already has a compiler generator from
[`(run (mix mix-source mix-source))`](lisp/native.ss). Feeding it a
[small interpreter for sparse polynomials](lisp/runtime/answer.scm)
builds an answer compiler. The [runtime](lisp/runtime/answers.ss)
substitutes the learned coefficients into the feature polynomials,
then calls that compiler on the resulting data. Later calls run the
generated Scheme on the same guest machine. The host still manages
analysis, exact row reduction, guards and switching. The whole adaptive
controller has yet to be self-hosted.

## Measuring the difference

One run with Chez Scheme 10.0.0 gave these counts. The first three
columns after the input separate ordinary guest execution, the same
analyzer allowed only at the initial worker entry, and switching inside
recursion with answer learning disabled. Adaptive mode enables both
changes. Inputs start with (1, 2) and continue with ones.

| Items | Plain steps | Entry only | Switch to loops | Adaptive steps | Plain ms | Adaptive ms |
|---:|---:|---:|---:|---:|---:|---:|
| 4 | 2,991 | 2,991 | 2,207 | 1,469 | 0.091 | 1.743 |
| 8 | 50,031 | 50,031 | 4,975 | 2,853 | 1.250 | 1.779 |
| 12 | 802,671 | 802,671 | 7,743 | 4,237 | 19.764 | 1.786 |
| 16 | 12,844,911 | 12,844,911 | 10,511 | 5,621 | 302.618 | 1.800 |
| 4,096 | — | — | — | 1,417,301 | — | 43.955 |

A step is a call to the guest [CEK machine's `step`](lisp/machine.ss).
This counts the generated loops, per-item guards, residual functions
and retries. Host analysis, cache lookup, interpolation and switching
are outside that meter. The [benchmark](runtime.ss) also measures elapsed
time from preparing each site through the final answer, including host
work, with fresh per-run caches. It reports the median of three runs
after loading the lab and its compiler generator. Input construction
and reference answers are outside the timer. Times vary by machine.
Dashes mean unexecuted configurations. For this family the independent
answer is 2ⁿ(n + 12), including at 4,096.

If all paths enter the invariant after h items and a version is found,
the loop strategy costs O(2ʰ(1 + n − h)) guest work for this binary
program. With a common suffix and a rank-two answer it takes at most
two full scans plus the prefix work, O(2ʰ + n). For fixed h = 2 both
are linear in n. These are unit-cost arithmetic counts. Exact integers
grow with n, and the original guest input remains reachable for retry.

### A test where exact argument matches cannot explain the gain

The [batch driver](runtime-lab.ss) maps the original guest procedure
over 96 versions of a list. Each uses a prefix (x, 3 − x), with x
ranging from 10 through 960 in steps of 10, and shares the very same
256-item tail. The two-step error is zero on all four sign paths.
The test records every state at that boundary and checks that **all
384 values of a² differ**. Exact memoization at this boundary has zero
hits. Calls deeper in the tree could still overlap.

| Strategy | Tail scans | Derived answers | Guest steps | Median ms |
|---|---:|---:|---:|---:|
| Switch to loops | 384 | 0 | 17,087,935 | 480.760 |
| Switch and learn | 2 | 382 | 161,133 | 6.583 |

For q prefixes and a shared tail of length m this takes the workload
from O(qm) after loop conversion to O(q + m) for fixed feature rank,
under the same arithmetic cost model. The driver checks every answer
against a closed form. The tests also run the original recursive
program on all 96 prefixes with a shorter shared tail.

### Where the optimization loses

* With 12 ones, d stays 1 in the observed run. Another item could change
  it. The analysis finds no loop, exhausts 16 probes and takes 22.718 ms
  versus 19.615 ms for the same 802,671 guest steps. Short successful
  runs also lose to setup cost.
* A prefix of seven ones followed by 2 delays convergence until depth
  eight. At length 12 the adaptive run takes 57,349 steps. A later
  transition can miss the probe budget entirely. Worst-case search
  remains exponential.
* The worker must be a pure polynomial path sum in the
  [branch reader's fragment](lisp/branches/source.ss), with live
  arguments and exact rational state. The generated loop guards for
  exact integer items as it consumes them. On a failed guard it retries
  the current pure subtree from its entry tuple. On (1, 2, 1, 2, 1.5, 2)
  this costs four retries and 14,195 steps versus 12,399 plain.
* The answer cache requires the same version, membership in its invariant
  and object identity of the immutable list tail. An equal copy misses.
  An external request clears the samples. A failed loop contributes no
  evidence. A checkpoint preserves guest code and pending calls. A fresh
  base interpreter completes any pending siblings without the host cache.

[Tests](test-runtime.ss) cover 2,267 exhaustive short inputs across
three programs, invalid certificates, accidental equality, mixed
branches, multiple gains, cache eviction, effect order and budget
exhaustion. A quartic score requires three loop results. A second test
learns the two-coordinate answer 288 + 16ab on the plane d = 0. [Fresh-process replay](replay-runtime.ss) resumes both an
in-progress loop and a saved answer function.

## What this says about staging

An ahead-of-time compiler could generate guarded versions or embed this
entire policy. The experiment shows a difference in **which proofs a
bounded analysis finds** and **when their coefficients become available**.
The entry-only control is one concrete algorithm. Comparing it with
runtime switching cannot establish a limit on every static compiler.

The relevant precedents include [DyC's run-time specialization](https://projectsweb.cs.washington.edu/research/projects/unisw/DynComp/www/specialization.html),
[Müller-Olm and Seidl on polynomial invariants](https://www.uni-muenster.de/imperia/md/content/informatik/agmueller-olm/publications/ipl-poly-preprint.pdf)
and [Kiefer's linear-algebra account of weighted automata](https://arxiv.org/abs/2009.01217).
Here we combine a live inductive restriction, a proved linear feature
space and demand-driven identification of one suffix's answer function.
These are constructed examples. A useful next test would compare the
adaptive policy with a compiler that emits guards ahead of time and a
direct calculation of the suffix transfer matrix. The latter can learn
all coefficients in one pass, including ones that callers never need.
Measuring the crossover against rank and number of queries would tell
us when learning from calls pays for itself.
