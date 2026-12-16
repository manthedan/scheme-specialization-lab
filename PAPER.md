# What can an optimizer learn about its own execution?

**Self-application, interpreter collapse and representation discovery in Scheme**

Scheme Specialization Lab · Working paper · 16 December 2026

[Run the central experiment](self-optimize.ss) · [Inspect the measurements](paper/self-optimize.txt) · [Browse all 160 programs](COMPLEXITY.md) · [Reproduce the results](#9-reproduction)

## Abstract

We ask whether an optimizer can use the same transformations on its own implementation that it uses on ordinary programs. We combine a self-applicable partial evaluator, a self-interpreter and a small optimizer written in the interpreted language. With two interpreters wrapped around a compiler generator, generating a compiler for order predicates takes 32,129,768 abstract-machine transitions. Removing the interpreters brings this to 16,760. The guest optimizer then rewrites its own residual code and uses the result to reduce the generator's cost to 13,720. The starting generator without interpreters takes 12,830. The difference exposes a cost of specialization that a comparison against the tower alone would hide.

A second line of experiments asks which facts about a computation must survive optimization. For finite relations we give a checkable condition for preserving every future query, and exhibit a family where searching for auxiliary facts avoids an exponential intermediate representation. On a separate development suite of 160 recursive Scheme programs, 133 generated implementations pass correctness and growth checks. Of those, 123 use less measured work at a shared input size. The full discovery system still depends on host Scheme. We propose a test for closing that gap by making the representation search itself an input to optimization.

## 1. The experiment we wanted to run

Imagine saving a running compiler to disk just before it reads a source file. Its input is unknown, but its interpreter, the language definition and much of its control state are already fixed. How much of that machinery must run again when the file arrives?

A second question follows. Suppose we discover how to remove that machinery. Can the program that performs the removal benefit from its own rule?

These questions suggest three separate tests of generality.

| Vary this | Hold this fixed | What a success establishes |
|---|---|---|
| The algorithmic problem | The discovery procedures | One analysis can find useful structure across tasks. |
| The source language | The compiler generator | Changing an interpreter can change the generated compiler without editing the generator. |
| The program's role | The optimization rule | A pass can operate on the compiler or on its own implementation. |

A high score on the first test says little about the other two. A recognizer for edit-distance recurrences could do well on many similar problems while being unable to process one line of its own implementation. Conversely, an optimizer that can simplify itself might remove a great deal of interpretive overhead while leaving every exponential search intact.

We therefore use **self-application as an experimental control**. Whenever possible we retain the unwrapped program, the interpreted version, the specialized version and a version processed by the guest optimizer. We compare the programs they produce as well as their costs.

## 2. Which parts can process themselves?

The implementation has a small guest Lisp and a larger Chez Scheme host. The distinction matters whenever we use the word *self*.

| Component | Input and output | What is implemented today |
|---|---|---|
| [`mix`](mix.scm) | Staged source and a static argument → residual source | Accepts its own source. The guest can execute the bootstrap. |
| [Guest evaluator](lisp/self.scm) | Core syntax and an environment → value | Can interpret another instance of itself. |
| [Online specializer](lisp/stage.ss) | Core term with unknowns → residual guest code | Runs in Chez. Removes interpreter layers and residualizes dynamic recursion. |
| [Identity elimination](lisp/reflection/identity.scm) | Guest core syntax → guest core syntax | Can transform its own residual implementation. |
| [Finite representation learner](lisp/research/direct.scm) | Relations and an observation → proposed smaller machine | Guest search can analyze its output again. Chez checks the proposal. |
| [Structural discovery](lisp/structural/discover.ss) | Recursive Scheme definitions → plan → guest code | Host procedures choose among implemented families of analyses. |

### 2.1 A compiler generator in three equations

Write `M` for the source of `mix`, `I` for an interpreter and `p` for a program in the language of `I`. Let `S(P,s)` denote specialization and `run` turn residual source into a callable program. We use the three [Futamura projections](https://static.aminer.org/pdf/PDF/001/006/665/partial_evaluation_of_computation_process_an_approach_to_a_compiler.pdf).

```text
residual program     R = S(I, p)       run(R)(x) = I(p, x)
compiler             K = S(M, I)       run(K)(p) ≃ S(I, p)
compiler generator   G = S(M, M)       run(G)(I) ≃ S(M, I)
```

Here ≃ means equivalent generated behavior. We can test a stronger property on our examples. The generated programs are equal as Scheme data. In particular, `run(G)(M)` reconstructs `G` exactly.

The input language of `mix` is deliberately small. Its author marks operations for later execution, lifts static values into code and distinguishes walking known syntax from looping over unknown input. In the specializer's own source, the rule for walking a subtree contains the expression `(loop (walk (cadr s)))`. When the subtree is unknown until a program arrives, that loop becomes recursion in the generated compiler. A later backend can lower the resulting arithmetic to [machine code](word.ss). The self-applicable specializer can stay in Scheme.

### 2.2 A state that can be saved

The [guest machine](lisp/machine.ss) represents control, environment and continuation explicitly, hence the name CEK. We call a transition one application of its `step` procedure. A state can also request a value from a handler. We can serialize a portable state, restore it in another process and supply the next value there.

In [one test](worlds.ss), the program has already read a clock and a forecast. It is waiting for a numeric reading. The morning continuation specializes to `(+ (+ (* x x) (* 3 x)) 2)`. The evening continuation still requests a random value. Compiling the morning case must neither repeat past requests nor speculate about the evening draw. Our tests compare result and ordered request tape where effects are involved.

The same mechanism [pauses self-application](save.ss) and [resumes it in a new process](boot.ss). This is a serializer for the machine's portable values. A live operating-system resource needs an explicit representation and a handler.

## 3. Putting the compiler generator inside the tower

### 3.1 Protocol

We first run the guest specializer on its own source as both arguments. That bootstrap costs 2,471,361 transitions. We wrap the resulting generator in zero, one or two copies of the plain guest interpreter. The generator's **input language is still unknown** when we collapse each tower. Only afterwards do we give it the [order-predicate interpreter](lisp/structural/order.scm).

We separately wrap a small guest optimizer in the same layers. For both the generator and the optimizer, collapsing at each of the three depths produces exactly the same core syntax as collapsing at depth zero. This comparison happens before we test any interpreter input.

Let `G₀` and `C₀` be the collapsed generator and optimizer. Subscripts below count cleanup passes. Let `eval(P, x)` mean execution of a guest core term with input `x`.

```text
C₁ = eval(C₀, C₀)     optimize the optimizer
G₁ = eval(C₁, G₀)     use that result on the compiler generator
```

The [driver](self-optimize.ss) checks all of the following by structural equality.

```text
eval(C₁, C₀) = C₁     the improved pass reproduces its implementation
eval(C₁, C₁) = C₁     another pass leaves that implementation alone
eval(C₁, G₁) = G₁     the generator is also stable under the rule
eval(G₁, M)  = G      the cleaned generator reproduces the original generator source
```

The last equality crosses two levels of representation. `G₁` is executable core code. Its answer is the staged source `G`, which can be used again to generate compilers.

### 3.2 The rule and its cost

The online specializer introduces temporary bindings to preserve evaluation order and sharing. Sometimes the only use of a binding is to return it immediately. The guest optimizer traverses core syntax bottom up and performs one rewrite.

```scheme
((lambda (v) v) e)   ⇒   e
```

In call-by-value evaluation, constructing the anonymous identity has no observable effect. Both sides evaluate `e` exactly once and return its value. The rewrite performs no substitution. It also preserves failure or divergence of `e`. The pass leaves quoted data and function annotations alone, and requires an anonymous function with the very same binder and body variable. Tests include nested applications, a recursive binder and an ordered trace.

An eliminated call costs exactly five transitions on this machine. The machine enters the application, constructs the closure, switches to the argument, applies the closure when the argument returns, and looks up the bound variable. The work inside the argument is common to both programs.

This gives a prediction independent of timing. Count immediate identity applications visited in a separate trace of the uncleaned code, multiply by five, then compare with the measured decrease. Cleanup can expose additional identities in general. For all eight workloads in Tables 2 and 3 the simple prediction is exact.

### 3.3 Results and the missing control

**Table 1.** Guest transitions to produce the same order compiler. Each row starts with a different tower around the same generator.

| Interpreter layers | Before collapse | After collapse | After self-applied cleanup |
|---:|---:|---:|---:|
| 0 | 12,830 | 16,760 | 13,720 |
| 1 | 589,013 | 16,760 | 13,720 |
| 2 | 32,129,768 | 16,760 | 13,720 |

With two layers, the original runs for roughly 2,342 times as many steps as the cleaned version. The zero-layer control changes its interpretation. Collapse introduces 3,930 steps on the unwrapped generator. Cleanup recovers 3,040 of them, leaving **890 extra steps**. A compiler that already has the direct generator should keep it for this workload.

**Table 2.** Cost of running the optimizer on code. Each column produces identical output for a given row.

| Code being optimized | Original pass | Collapsed pass C₀ | Self-cleaned pass C₁ | Identity calls in C₀ |
|---|---:|---:|---:|---:|
| C₀ | 42,244 | 53,082 | 44,972 | 1,622 |
| G₀ | 167,370 | 209,570 | 177,970 | 6,320 |

The optimizer actually gets cheaper when it processes its collapsed implementation. There is a setup cost. Starting with C₀, producing C₁ costs 53,082 steps and saves 31,600 on each subsequent cleanup the size and shape of G₀. Two such runs repay that cost. This calculation assumes that C₀ is already available. The original pass is cheaper still.

### 3.4 Does the order of specialization matter?

In the successful experiment we first pay for the bootstrap and supply an already generated G to the tower. As a control we instead put the expression `mix(M, x)` under the tower, with `M` static and the interpreter `x` unknown. This asks the online specializer to handle the machinery of generating a compiler as well as the interpreter layers in one pass. The two expressions are intended to produce the same function of `x`.

With a budget of five million visits to core terms per collapse, the combined expression succeeds at depths zero and one and exhausts the budget at depth two. The experiment checks the successful results on the order interpreter and on M. The precomputed generator collapses at all three depths. This shows sensitivity to where we put the stage boundary. Exhaustion establishes neither nontermination nor that the separated route has lower total cost.

Fuel counts host visits to syntax, a different unit from guest transitions. Host collapse, syntax conversion, loading and garbage collection are outside the transition counts. We measure a change in the program the machine executes. An end-to-end deployment decision would also need those costs.

## 4. Changing the language without changing the generator

**Table 3.** Guest transitions to generate a compiler from a language definition. The last column counts immediate identity calls during execution of G₀. Compiler generation ends before the generated compiler reads a source program.

| Input to the generator | Direct G | Collapsed G₀ | Cleaned G₁ | Identity calls in G₀ |
|---|---:|---:|---:|---:|
| [Specializer](mix.scm) | 66,231 | 86,506 | 70,941 | 3,113 |
| [Lexical closures](interpreter.scm) | 41,506 | 53,836 | 43,696 | 2,028 |
| [Order tests](lisp/structural/order.scm) | 12,830 | 16,760 | 13,720 | 608 |
| [Decision trees](lisp/structural/certificate.scm) | 12,545 | 16,425 | 13,435 | 598 |
| [Relation transfers](lisp/research/transfer.scm) | 16,775 | 21,980 | 18,005 | 795 |
| [Stream monitors](lisp/reflection/monitor.scm) | 27,635 | 36,305 | 29,855 | 1,290 |

For each row, all three routes produce exactly the syntax obtained by specializing `mix` directly on the same input. For the five interpreters we also use the compiler from G₁ to compile example programs, compare their syntax with direct specialization, and check executions against both interpretation and a reference answer. The first row tests regeneration.

The monitor language is a new test of the interface. Its author supplies the semantics of `always`, `eventually`, Boolean connectives and numeric comparisons. The policy is static. The length and contents of the stream are unknown. For example,

```scheme
(always (or (< reading 1) (= reading 2)))
```

compiles to the following body, with `loop` bound to the residual function.

```scheme
(if (null? x)
    '#t
    (if (if (< (car x) '1) '#t (= (car x) '2))
        (loop (cdr x))
        '#f))
```

The policy tree and operator dispatch disappear. The early exit and the loop over readings remain. We tested this policy and an existential policy on every stream of length zero through five over {−1, 0, 1, 2}. There are 1,365 streams and 2,730 policy–stream pairs. The staging choices are explicit in the interpreter. Inferring those choices from an unstaged evaluator remains an open problem for the lab.

## 5. Discovering facts about future execution

Removing dispatch can make an exponential algorithm a faster exponential algorithm. To change the algorithm we need a reason to share work, discard a candidate or replace a history with a summary. We use a specific operational meaning of *understanding* here. A proposed fact must predict something about future executions and support a checkable transformation. Two examples illustrate the distinction between proposing a rule and proving when it applies.

### 5.1 When may a stack forget an element?

Consider a recursive function that scans the rest of a list for the first value satisfying `P(query, value)`. A right-to-left implementation wants to pop a farther value *F* when it encounters a nearer value *N* that cannot use *F*. The proposed rule is valid if, for all future queries *Q*,

$$
\neg P(N,F) \ \land\ P(Q,F) \quad\Longrightarrow\quad P(Q,N).
$$

For a strictly warmer reading, failure of the first comparison gives *F* ≤ *N*. If *Q* < *F*, then *Q* < *N*. The nearer reading will win. Repeating the argument along a chain of removals preserves the first match. Every item enters once and leaves at most once, giving linear work for the scan.

For equality, take *(Q,N,F) = (0,1,0)*. The nearer one cannot use the farther zero, but the next zero needs it. A compiler that matched only the shape of the recursion could introduce a wrong answer.

The [discovery pass](lisp/structural/forget.ss) uses a compiler produced by the third projection to evaluate each predicate on the three order cases. For the admitted grammar of comparisons and conditionals, every weak ordering of three numbers has a representative in {0,1,2}³. The checker can therefore settle the implication with at most 27 triples. Among the eight truth tables, equality alone fails. The [experiment](reflect.ss) also compares the seven generated scans against the originals on 364 lists each. These 2,548 tests exercise code generation. The order argument explains why the discard rule holds for arbitrary lengths. A five-degree offset falls outside that argument.

### 5.2 What if useful facts cannot be asked as queries?

Take a finite set of points *X*, one relation for each instruction *a*, and a goal set *H*. A state *S* is a set of possible points. Let *Tₐ(S)* be the union of all successors of points in *S*. A query asks whether some execution of a future block reaches *H*. Blocks permit sequencing, nondeterministic choice and any finite number of repetitions.

A backward search can start with *H* and repeatedly ask which points can reach the current test in one instruction. It can omit any test expressible as a union of existing tests. This method has a subtle limitation. Its vocabulary contains only questions obtainable from the original goal.

The [alternative search](lisp/research/direct.scm) can propose auxiliary features *Fᵢ* from the transition graph, such as the predecessors of a shared destination. It closes these features under preimages and unions, then tries to reconstruct the goal. A proof obligation separates this heuristic from the correctness of an accepted result.

**Proposition.** Define the encoding *E(S)* to contain feature index *i* exactly when *S* intersects *Fᵢ*. Let *Uₐ* be a candidate transition on feature sets and *D* a Boolean decoder. Suppose the transitions preserve unions and the decoder maps union to disjunction, including the empty case. It suffices to verify for every point *x* and instruction *a* that

$$
E(T_a(\{x\})) = U_a(E(\{x\})), \qquad
D(E(\{x\})) = [x \in H].
$$

Then the encoded machine gives exactly the same existential answer as the original on any initial set and any future block in this language.

**Proof.** Every set is a union of singletons. The encoding distributes over union by the intersection test, so both equations extend to arbitrary sets. Composition preserves the transition equation. Choice preserves it by union. Repetition is the union of all finite iterates, each covered by induction. On finite sets the increasing sequence of accumulated results stabilizes. Applying the decoder gives the claim. ∎

The [checker](lisp/research/lab.ss) also reconstructs the proposed features from their witnesses and checks the supplied input encoding. The machine format enforces the union laws by construction. The proposition says nothing about whether search finds the features, whether the representation is smallest, or what happens if we change existential choice to counting.

### 5.3 A family where the search order changes the complexity

A packet names one or two distinct ports among *w* ports. Rotation and exchange permute ports. Dispatch picks either named port and routes it through a fixed permutation. The query asks if some packet mentions a port in a designated half. The learner receives [opaque relations](lisp/research/families.ss) and the goal mask.

The implementation uses powers of two from 4 through 128. For even *w* with a routing permutation, every question obtained by a sequence of primitive preimages from the goal denotes a subset of *w/2* ports. Every such subset occurs because rotation and transposition generate all permutations. Dispatch also pulls a half-set back to a half-set. Singleton packets distinguish the subsets. No distinct half-set is contained in another, hence none of the corresponding questions is a union of the others. The original search requires exactly $\binom{w}{w/2}$ questions.

The predecessors of one shared dispatch destination reveal all packets containing a particular port. The new search obtains the other ports by preimage and recovers the original question as a union. It manipulates *w* features over *w(w+1)/2* points. On this family the successful search uses polynomially many operations on polynomial-size masks. The exponential object avoided is an intermediate collection of questions.

**Table 4.** Discovery work, including guest collection charges. The earlier route includes factoring its learned machine. Both routes have a 256-fact cap. Required question counts are derived analytically. A cap entry records an observed refusal to continue.

| Family | Input points | Required questions | Direct bits | Earlier work | Direct work |
|---|---:|---:|---:|---:|---:|
| 2-bit register | 4 | 2 | 2 | 18,118 | 20,151 |
| 8-bit register | 256 | 70 | 8 | 16,099,814 | 1,872,665 |
| 10-bit register | 1,024 | 252 | 10 | 242,461,287 | 9,603,332 |
| 8 ports | 36 | 70 | 8 | 5,568,481 | 307,827 |
| 16 ports | 136 | 12,870 | 16 | Cap | 1,866,529 |
| 64 ports | 2,080 | 1,832,624,140,942,590,534 | 64 | Cap | 118,840,749 |

The [register family](DIRECT.md) still requires an exponential input table in its bit width. The packet family avoids that confound. Counts exclude host table construction, certificate checking and subsequent compilation. The smallest register is a case where the new search costs more.

There is a useful lower bound at 64 ports. For any set of at most 32 possible ports, the union of all half-sets it misses recovers its complement. Larger sets hit every half-set. Singleton packets make every set of ports realizable. There are therefore $1+\sum_{i=0}^{32}\binom{64}{i}$ distinct observable cases, more than $2^{63}$. An exact fixed-width summary needs at least 64 bits, excluding shared code and tables.

The result has a surprising consequence. Two sets of 33 possible ports can have identical futures for this goal. The 64-bit encoding can still distinguish them. **Keeping distinctions that the current language cannot observe can make the implementation easier to discover.** It can also make a new goal cheap. In the measured run, changing the question to port zero alone reused the transfer code and cost 7,627 guest work units.

Our [exhaustive two-point test](test-direct.ss) enumerated 16 choices for each of two relations and four choices for the goal, giving 1,024 machines. The direct strategy certified 881 cases and missed 143. A certificate can describe a machine of the same size. Reapplying the learner to the learned eight-bit register recovered identical data, and reapplying it to the 64-port result recovered the machine up to renaming. These are tests of stability on output machines. They do not show that the learner has optimized the program that conducts the search.

### 5.4 Separating discovery from compilation

The representation learner and the compiler generator can work together. On an eight-bit register, start from the singleton value 1 and ask whether the low bit can be set after any number of rotations or swaps followed by a copy-or instruction. The [block evaluator](lisp/research/analyze.scm) can interpret the transition table or call a specialized transfer function produced via the third projection. The block itself stays dynamic.

**Table 5.** The [same query](research.ss) under two representations and two execution strategies, in guest work units. Every run returns true.

| Representation | Interpreted transfers | Compiled transfers | One-time transfer compilation |
|---|---:|---:|---:|
| 256 concrete rows per instruction | 432,062 | 124,758 | 213,645 |
| 8 learned rows per instruction | 20,234 | 6,810 | 7,557 |

Reading down a column isolates the effect of the representation. Reading across a row isolates specialization. Obtaining the eight rows took another 637,127 units of backward search and 801,597 of lowering. Building the transfer compiler cost 16,775 after the shared generator bootstrap. With that compiler already available, the small query saves 425,252 units relative to interpreting the concrete table. Four repetitions pay for search, lowering and transfer compilation. Against an already compiled concrete table it would take longer. These calculations omit the host costs listed above.

## 6. Recursive Scheme as a development benchmark

### 6.1 Design and results

We use 160 local programming exercises in the style of coding challenges. They were written with the language and its evolving capabilities in mind. No online judge was involved. We keep unsupported tasks in the denominator.

The source and generated programs run on the same machine. Here **work** is CEK transitions plus [metered collection operations](challenges/common.ss), including trie accesses and copying, bucket comparisons, tree operations and bitmap word charges. Exact arithmetic otherwise counts at unit cost. We exclude compilation, test generation, the oracle and garbage collection. Thus the metric is a deterministic proxy for execution work. It does not model the bit complexity of arbitrary integers or machine time.

The [initial suite](challenges.ss) uses reference answers and direct comparisons on small inputs. The [expansions](challenges/arena.ss) use a separate [memoizing evaluator](challenges/oracle.ss) that shares source lowering. A wrong answer aborts the run. For each supported program, two successive doublings at sizes 32, 64 and 128 must stay within a factor of 2.3 for a linear target, 2.7 for *n* log *n* or 4.6 for quadratic. The initial suite uses one sweep and the expansions use two deterministic input families. We also compare the source and generated program at a problem-specific shared size where naive execution is practical.

**Table 6.** Current results. The last column is a subset of the preceding one.

| Corpus | Tasks | Correct on tests and within growth target | Also cheaper at shared size |
|---|---:|---:|---:|
| [Initial exercises](challenges/baseline.scm) | 20 | 20 | 19 |
| [First expansion](challenges/arena-baseline.scm) | 100 | 87 | 80 |
| [Second expansion](challenges/extra-baseline.scm) | 40 | 26 | 24 |
| **Total** | **160** | **133** | **123** |

The first expansion originally scored 69 passes and 63 shared-size wins. We can [reconstruct that compiler](challenges/history/replay.sh) and reproduce its scores. The increase to 87 and 80 followed inspection of those tasks. It measures engineering progress on a known suite. The 40 later tasks offer a transfer check, though their authors knew the available analyses. There were 27 unsupported programs overall.

**Table 7.** Selected paired runs. Bounds are derived from source and generated control flow under the stated input assumptions. The finite growth test alone cannot establish them.

| Program | Shared size | Original work | Generated work | Worst-case time |
|---|---:|---:|---:|---|
| [Edit distance](examples/edit-distance.scm) | 7 × 7 | 6,182,832 | 11,755 | Exponential to quadratic for equal lengths |
| [Increasing subsequence](challenges/arena/order.scm) | 12 | 446,391 | 1,690 | Exponential to *n* log *n* on positive inputs |
| [Daily warmer](challenges/arena/beyond.scm) | 48 | 69,746 | 11,308 | Quadratic to linear |
| [Mismatch count](challenges/mismatches.scm) | 128 | 9,640 | 13,768 | Linear in both |
| [Wildcard matching](challenges/arena/grids.scm) | 8 | 1,104 | 11,542 | Exponential to quadratic, slower here |
| [Largest histogram rectangle](challenges/arena/beyond.scm) | 48 | 109,634 | — | Quadratic source, no plan |

The [complete table](COMPLEXITY.md) gives input restrictions, bounds and failures. Wildcard matching illustrates the cost of computing every cell when a top-down search can stop early. Histogram area illustrates a limit of the proof in Section 5.1. Knowing the first greater neighbor does not supply both boundaries and a running area.

### 6.2 Where did the algorithm come from?

**Edit distance.** The source has three calls on mismatching heads. Unfolding the constructors reveals suffix offsets (1,0), (0,1) and (1,1). Advancing the first list and then the second reaches the same suffix pair as the diagonal call. The [grid pass](lisp/structural/grid.ss) uses this equality to schedule each pair once. The source supplies the guards, costs and boundaries. The authors supplied the suffix model and grid schedule. For lengths *m* and *n*, a full grid takes Θ((*m*+1)(*n*+1)) work. The [native implementation](STRUCTURAL.md) uses one vector along the shorter axis and a saved diagonal. The guest implementation also uses a linear continuation stack.

**Joint observations.** In [a branching assignment problem](examples/three-boxes.scm), each item goes to exactly one accumulator. We ask whether all accumulators can be positive on a single path. With one positive item, each accumulator can be positive on some path, but no path fills two of them. Joining those marginal facts independently would give the wrong answer.

The [branch analysis](BRANCHES.md) keeps conjunctions within each alternative, verifies symmetries of the simultaneous updates and the observation, and groups interchangeable requirements before enumerating subsets. With 64 identical boxes there are 65 cardinalities. A guest learner proposes a saturating counter. A [checker](lisp/branches/chain.ss) verifies every action and readout on the chain. On 63 positive items the generated program returns false in 8,263 work units. The source must visit 64⁶³ leaves because every branch fails. The leaf count follows from the recurrence. Only the generated program ran at that size.

**A boundary case.** The [Sudoku example](SUDOKU.md) explicitly calls a finite graph-colouring library. From pairwise conflicts the compiler reconstructs 27 nine-cell cliques, or 29 after adding diagonal conflicts. The clique implication and search kernel are supplied. On a puzzle selected to illustrate the benefit, first-solution search tries 527,362 legal placements, cell-only propagation tries 5,017 and group propagation tries 57. These are placements, a separate metric. Sudoku is outside the 160 tasks. Recognizing arbitrary recursive search as colouring remains open.

## 7. Relation to prior work and limits

[Futamura](https://static.aminer.org/pdf/PDF/001/006/665/partial_evaluation_of_computation_process_an_approach_to_a_compiler.pdf) connected specialization of interpreters with compiler construction. [Jones, Sestoft and Søndergaard's MIX](https://www.cs.tufts.edu/comp/150FP/archive/neil-jones/mix-partial-evaluator.pdf) demonstrated self-applicable partial evaluation for compiler generation. Our deliberately staged core makes the binding-time choices visible. [Amin and Rompf](https://www.cs.purdue.edu/homes/rompf/papers/amin-popl18.pdf) study the collapse of reflective interpreter towers. Our contribution here is a reproducible composition of those ideas with an explicit guest-to-guest cleanup pass, including a zero-layer control and a per-call accounting of the improvement.

[Cousot and Cousot](https://www.di.ens.fr/~cousot/COUSOTpapers/POPL77.shtml) provide the general framework for abstract interpretation. The finite relation experiment asks for exact agreement on one class of observations. The backward basis is closely related to the use of join-irreducible generators in [Myers, Adámek, Milius and Urbat](https://www8.cs.fau.de/ext/milius/publications/files/mamu_tcs15.pdf). Our comparison asks what changes when search may introduce questions outside the original family of observations.

[Liu and Stoller's work on dynamic programming via static incrementalization](https://www3.cs.stonybrook.edu/~liu/papers/DynProg-ESOP99.pdf) provides a precedent for deriving efficient algorithms from recursive programs. [Bolingbroke and Peyton Jones](https://www.microsoft.com/en-us/research/publication/supercompilation-by-evaluation/) investigate evaluation as a basis for supercompilation. Our structural passes make explicit choices of recurrence family, schedule, representation and proof rule. We have no general procedure for deriving those choices from unrestricted Scheme.

The strongest evidence varies by component. The finite simulation argument covers all blocks in its stated language. Identity elimination has a local semantics argument. Compiler equality and differential tests cover particular inputs. A score on a designed corpus establishes neither universal correctness nor the prevalence of an optimization in independently written programs. The host evaluator, staging discipline, syntax lowering and certificate checkers remain part of the trusted implementation.

## 8. The next experiment should put discovery inside the loop

The next target is a **self-applicable search for representations**. The demanding case is a learner that can identify redundant states in the execution of the learner itself. Running a learner twice on successive output machines is a useful control for that experiment.

### 8.1 Start with a decision the optimizer actually makes

In [the guest learner](lisp/research/learn.scm), a candidate mask arrives at a worklist. The learner decides whether it is already expressible as a union of accepted masks. For a fixed basis, the reference decision can be expressed as follows.

```text
covered = empty
for each feature F in the basis
    if F is contained in candidate
        covered = covered union F
accept as redundant exactly when covered equals candidate
```

The loop is exact because any feature used in a successful union must be contained in the candidate. Including every eligible feature cannot overshoot. This makes a tractable first target for self-application.

1. **Isolate the existing guest loop.** Extract the learner’s `cover` procedure, freeze the basis, leave the candidate dynamic, and generate a decision procedure. Keep the ordinary loop as the oracle. Test all candidates for small universes.
2. **Search for a sufficient summary of partial decisions.** At a fixed position, compare two partial executions by the outstanding elements still needed and the remaining eligible features. Try forgetting elements no remaining feature can affect. An uncovered, impossible element must cause rejection. It cannot simply disappear.
3. **Verify and reinstall.** Check that proposed summaries agree on the final decision and commute with processing the next feature. Use the verified decision procedure inside a fresh run of the original discovery workload, including cases that exhaust their budgets.
4. **Charge for reuse.** A growing basis can invalidate a compiled decision procedure. Measure compilation, checking, invalidation, peak live data and the number of calls before a basis changes. If updates arrive too frequently, keeping the ordinary loop is the correct result.

A first success would preserve the sequence of accepted features, rejected candidates and failure witnesses while reducing total discovery work on new machines. We would count an optimization that merely moves exponential work into table generation as a failure of this experiment.

### 8.2 Test generality on independent axes

| Proposed evaluation | Control | Result that would change our conclusion |
|---|---|---|
| Freeze the optimizer before collecting independently written challenge solutions. Include equivalent rewrites, renamed helpers and different recursion orders. | Current 160-task corpus and per-family results | Large losses under harmless rewrites would indicate dependence on surface syntax. |
| Add a stack bytecode evaluator with branches and a small relational query interpreter. Keep their interpreters unknown during generator cleanup. | Direct interpreter, direct generator and collapsed towers at each depth | Residual dispatch, explosive code growth or incorrect effects would expose limits of staging. |
| Run representation discovery on its own worklist decisions and on a second, unrelated analysis. | Direct host and guest searches, with each optimization disabled in turn | Savings confined to the training relation, or erased by compilation cost, would weaken the claim of reusable self-optimization. |

Across all three axes we should publish refusals, counterexamples and regressions alongside wins. A particularly useful result would be a failed transformation accompanied by the shortest future computation that distinguishes the states it tried to merge. That would turn a compiler's refusal into evidence about which fact its current representation lacks.

The central question is now concrete. Can the system derive a smaller account of its own search, prove that every remaining decision is preserved, and pay for the derivation before the search ends?

## 9. Reproduction

The [base implementation](https://github.com/rain-1/scheme-specialization-lab/tree/93458f67ae18f145846f5825236f0d9df8ca2588) contains the original experiments. The [experiment revision](https://github.com/rain-1/scheme-specialization-lab/tree/1c9341a76f95f305170049f286063ac6256fe6cd) adds the guest cleanup pass, the monitor interpreter and the combined tower experiment. The commands below pin the code and transcript used for the tables. We tested with Chez Scheme 10.0.0 and GNU Make on Linux. The historical replay also uses `patch` and `sha256sum`.

```sh
git clone https://github.com/rain-1/scheme-specialization-lab.git
cd scheme-specialization-lab
git switch --detach 1c9341a76f95f305170049f286063ac6256fe6cd
make self-optimize
make paper-check
```

The first target writes executable guest core terms and the residual monitor under `out/`. The [reference transcript](paper/self-optimize.txt) records every cell of Tables 1–3. The second target runs the full tests, checks that transcript byte for byte, rebuilds the challenge report, replays the historical compiler and runs the bounded comparison of representation searches.

| To inspect | Driver | Individual command |
|---|---|---|
| Checkpoints and interpreter layers | [worlds.ss](worlds.ss) | `make worlds` |
| Predicate compiler and forgetting proofs | [reflect.ss](reflect.ss) | `make reflect` |
| Discovery, factoring and query costs | [research.ss](research.ss) | `make research-test` |
| Direct search and its limits | [direct.ss](direct.ss) | `make direct-compare direct-test` |
| Recursive branches and joint observations | [branches.ss](branches.ss) | `make branches-test` |
| Challenge results and historical comparison | [report.ss](challenges/report.ss) | `make report arena-first` |
| Constraint propagation and solver replay | [sudoku-bench.ss](sudoku-bench.ss) | `make sudoku-test` |

The lab evaluates trusted generated Scheme. Run it on sources you trust.

## References

- Nada Amin and Tiark Rompf (2018). [Collapsing Towers of Interpreters](https://www.cs.purdue.edu/homes/rompf/papers/amin-popl18.pdf). *Proceedings of the ACM on Programming Languages*, POPL.
- Max Bolingbroke and Simon Peyton Jones (2010). [Supercompilation by Evaluation](https://www.microsoft.com/en-us/research/publication/supercompilation-by-evaluation/). *Haskell Symposium*.
- Patrick Cousot and Radhia Cousot (1977). [Abstract Interpretation: A Unified Lattice Model for Static Analysis of Programs by Construction or Approximation of Fixpoints](https://www.di.ens.fr/~cousot/COUSOTpapers/POPL77.shtml). *POPL*, 238–252.
- Yoshihiko Futamura (1999 reprint). [Partial Evaluation of Computation Process—An Approach to a Compiler-Compiler](https://static.aminer.org/pdf/PDF/001/006/665/partial_evaluation_of_computation_process_an_approach_to_a_compiler.pdf). *Higher-Order and Symbolic Computation* 12, 381–391.
- Neil D. Jones, Peter Sestoft and Harald Søndergaard (1989). [Mix: A Self-Applicable Partial Evaluator for Experiments in Compiler Generation](https://www.cs.tufts.edu/comp/150FP/archive/neil-jones/mix-partial-evaluator.pdf). *Lisp and Symbolic Computation* 2, 9–50.
- Yanhong A. Liu and Scott D. Stoller (1999). [Dynamic Programming via Static Incrementalization](https://www3.cs.stonybrook.edu/~liu/papers/DynProg-ESOP99.pdf). *European Symposium on Programming*.
- Robert Myers, Jiří Adámek, Stefan Milius and Henning Urbat (2015). [Coalgebraic Constructions of Canonical Nondeterministic Automata](https://www8.cs.fau.de/ext/milius/publications/files/mamu_tcs15.pdf). Author preprint.
