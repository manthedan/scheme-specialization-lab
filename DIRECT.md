# Learning the small machine first

The [previous experiment](OBSERVATIONS.md) discovered 70 questions about an eight-bit register and then compressed their answers into eight bits. This time the guest Lisp discovered the eight bits **under a hard budget of eight accepted features**. The 70-question table never existed on this path.

The change was to let the learner ask a question the original program could never ask.

## Run it

- **`make direct`** runs the direct pass alone, compiles the largest result and replays a saved analyzer in a fresh process.
- **`make direct-compare`** also runs the previous learner and factorization under a 256-fact search cap. It checks that large controls stop for the expected reason.
- **`make direct-test`** adds independent executions, comparisons with the previous machines, scrambled labels, corrupted proofs and exhaustive small cases.
- **`make research-repl`** loads both approaches for experiments.

```scheme
(define d (discover-direct (half-register 8) 8 8))
(atoms (direct-machine d))         ; 8
(map cdr (direct-facts d))         ; paths back to the discovered feature
(ask d (singleton 16) '())         ; #f
(ask d (singleton 16) '(rotate))   ; #t
```

The initial set contains one value, 16. Rotating it right yields 8, which has a bit set among the low four. The two optional bounds limit the accepted facts in one attempt and across all attempts. Defaults are 64 and 256. The benchmarks use 256 for both, irrespective of the answer size.

## Where the first bit came from

The input consists of an observation mask and tables of opaque points and possible successors. The Lisp receives neither the register width nor the bit layout. Consider just the low two bits of one instruction, which overwrites the low bit with the OR of the pair.

| Input | Output | Another input has the same output |
|---|---|---|
| 00 | 00 | No |
| 01 | 01 | No |
| 10 | 11 | Yes |
| 11 | 11 | Yes |

The last column is exactly the second bit. The learner found it by asking **which sources share a successor with some other source?** A forward and backward scan of each relation suffices. No pairwise comparison of all source rows is needed.

Pull that feature backward through rotation and swap to obtain the other individual bits. Pulling it or its descendants through the OR instruction only needs unions of those bits. The requested low-half goal also decomposes into a union. Now the learner can stop. Even though no future program tests just that second bit under the original goal, the bit is useful for implementing every future program.

## How discovery runs

The [probe generator](lisp/research/probes.scm) looks for shared successors, sources of a particular shared destination, sources that branch, and sources with no successors. It skips constant masks. If these structural probes find nothing, it tries points that leave the observed set after one step. This last case handles some machines consisting entirely of permutations.

The [guest controller](lisp/research/direct.scm) tries distinct seeds with the existing [backward search](lisp/research/learn.scm). Each attempt must finish closing its features under preimages and unions. The [decoder search](lisp/research/retarget.scm) must then express the **original** goal as a union of those features. Only then does the [lowering pass](lisp/research/lower.scm) emit a machine. All these steps run in the guest. The source tables are constructed in Chez.

`(direct-trace d)` reports the probe kind, instruction, seed mask, accepted count and outcome for each attempt. A trial can exhaust its limit or fail to cover the goal. An unsuccessful search returns a plan with `(direct-machine d)` equal to `#f`. It neither uses partial results nor starts the old search in the background. An empty observation has a direct zero-bit solution.

### Why a guess is safe

The [checker](research-lab.ss) reconstructs every claimed feature by following its witness backward from the proposed seed. Write E for the encoding that sets bit *i* when the input set intersects feature *i*. For every original point *x* the checker independently verifies three properties.

1. The supplied input row agrees with E({*x*}).
2. The generated observation on that row equals membership of *x* in the requested goal.
3. For every instruction *a*, encoding every successor and taking their union gives exactly the result of running the generated instruction on E({*x*}).

Both sides preserve union, including the empty union. Those equations therefore hold on **all sets**. Composition covers sequences, union covers nondeterministic choice, and iterating from zero repetitions covers finite loops up to their least fixed point. The proof never enumerates future words or all sets of possible inputs.

The witness of a direct feature describes how to derive it from the seed. It can be invisible to the original goal. Only the older observation-based plans support `separate` as an explanation of different observable answers.

## Measurements

Each successful direct run below used one seed. The old work includes backward discovery, lowering and row factorization. The direct work includes probe generation, trials, decoder search and lowering. Both count guest CEK transitions plus metered collection and bitmap work. Host table construction, proof checking, serialization, later transfer compilation and query execution are excluded. Wall time may scale differently.

| Source | Points | Required old tests | Direct bits | Old work | Direct work |
|---|---:|---:|---:|---:|---:|
| 2-bit register | 4 | 2 | 2 | 18,118 | 20,151 |
| 4-bit register | 16 | 6 | 4 | 126,600 | 88,413 |
| 6-bit register | 64 | 20 | 6 | 1,269,368 | 395,567 |
| 8-bit register | 256 | 70 | 8 | 16,099,814 | 1,872,665 |
| 10-bit register | 1,024 | 252 | 10 | 242,461,287 | 9,603,332 |
| 12-bit register | 4,096 | 924 | 12 | Hit cap | 60,951,983 |
| 4-port packets | 10 | 6 | 4 | 109,274 | 63,038 |
| 8-port packets | 36 | 70 | 8 | 5,568,481 | 307,827 |
| 16-port packets | 136 | 12,870 | 16 | Hit cap | 1,866,529 |
| 32-port packets | 528 | 601,080,390 | 32 | Hit cap | 13,394,093 |
| 64-port packets | 2,080 | 1,832,624,140,942,590,534 | 64 | Hit cap | 118,840,749 |

The direct pass costs more at two bits. It uses **8.6× less work at eight bits** and **25.2× less at ten**. A cap entry means the old search actually tried to exceed 256 accepted facts. The required counts there are derived below. No elapsed time or completed work is extrapolated.

The register table still has 2^w points. To separate this input cost from the cost of discovery, the second experiment uses a source with only a quadratic number of points.

## A 64-port experiment with a provable lower bound

A [packet](lisp/research/families.ss) names one port or two distinct ports. Rotation and exchange permute the port names. Dispatch nondeterministically chooses one of the named ports, applies a fixed routing permutation and produces a single-port packet. We ask if any possible packet mentions a port in the first half.

For *w* ports there are *w*(*w* + 1)/2 points. The learner sees only their relations. In this case every source shares a successor under dispatch, so the shared-source test is constant. The next probe takes all predecessors of one shared destination. It happens to pick out exactly the packets containing one particular port. Closing under preimages discovers the other ports.

**Why the old search explodes.** Suppose the question asks about any of *k* ports. Each primitive preimage gives another *k*-port question, including dispatch because its routing map is a permutation. Rotation and transposition generate every permutation, so every choice of *k* ports occurs. The singleton packets distinguish all those questions. No one of them is a union of the others, because none is a proper subset of another. Consequently the previous approach must retain exactly C(*w*, *k*) questions. The low-half register family has the same count by the [original argument](OBSERVATIONS.md#why-the-gap-grows).

**Why 64 bits are necessary.** Any set of possible ports can be represented by a set of singleton packets. For sets of at most 32 ports, the failed 32-port questions recover every missing port. Larger sets pass every question. That gives 10,139,684,107,326,071,076 different observable cases, more than 2^63. The direct machine therefore uses the minimum number of bits for an exact fixed-width summary of this family. That bound excludes shared code and input tables.

**Why the new route scales differently.** On these packet instances the first probe accepted by the learner generates exactly *w* features. Each of three relations is scanned once per accepted feature during closure and again during lowering. The searches for unions compare at most *w* masks at a time. This gives polynomially many operations on polynomial-size masks. The input and encoding tables are still real costs. The exponential improvement concerns the intermediate search for this family, with no claim of such a bound for general relations.

## What the smaller machine remembers

Consider two histories on eight ports, {0, 1, 2, 3, 4} and {1, 2, 3, 4, 5}. Every four-port question accepts both. All their observable futures agree. If tomorrow's question is about port zero alone, the old signature has lost the answer. The direct encoding still has it.

```scheme
(define routing (discover-direct (packet-machine 8)))
(define port0 (retarget routing (packet-goal 8 zero?)))
(car port0)                                       ; 1
(eq? (cdr port0) (cdr (direct-machine routing)))    ; #t
```

On 64 ports, replacing the decoder cost 7,627 guest work units and reused the same compiled transfer code. Applying discovery to that 64-bit machine itself found a new seed at the goal boundary. It reproduced the machine up to a permutation of bits in 5,736,241 work units. Reapplying it to the eight-bit register result reproduced exactly the same machine data in 113,722 units.

The [driver](direct.ss) writes the two machines and the compiled packet transfer under `out/direct-*.scm`. The [restart](replay-direct.ss) loads the compact analyzer from `out/direct-query.img` in a process with only the core runtime and virtual machine. Four new blocks returned true, false, true and true.

## Limits and checks

The [tests](test-direct.ss) establish that the old and new output machines agree up to bit renaming on six small controls. They also scramble point numbers and instruction names, reverse instruction order, check 5,120 block/input cases against independent list-based reachability, and reject corrupted certificates. Adding an AND operation to the three-bit register defeated a three-feature budget. With more room the learner recovered seven features.

On all 1,024 possible two-point machines with two relations and one goal, the bounded strategy certified 881, including 88 after retries. It returned an explicit miss on 143. These counts measure whether this strategy found a valid representation. They do not measure how often it shrank one. Even an identity relation with an always-true point observation can lack a nonconstant probe. Trying one structural seed at a time is incomplete.

The result is specific to finite relations with existential observations. The search strategies are programmed, the feature masks and their transition rules are discovered, and the host verifies them. The [next experiment](BRANCHES.md) extracts such relations directly from a fragment of recursive Scheme and also handles numeric sums over branches.
