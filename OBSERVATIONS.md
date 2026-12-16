# What can an analyzer forget about its own state?

An eight-bit machine went through two passes in the guest Lisp. The first produced **70 tests**. None is a union of the other tests. The second took the resulting machine and its input encodings and recovered **eight bits**. It reproduced the original transition table and observation mask exactly. Seven bits would have been too few.

The surprising part is what the eight bits mean. Some pairs of codes have identical observable futures. Keeping those extra distinctions can make the transition program smaller.

- Run **`make research`** to reproduce the figures, generate the machines, checkpoint the analyzer and restart it in another process.
- Run **`make research-test`** for the same experiment and the independent checks. The main **`make test`** target includes both.
- Run **`make research-repl`** to try the examples below. The [driver](research.ss) contains the assertions and [research lab](research-lab.ss) contains the certificate checkers.

After the run, inspect `out/low-half-tests.scm` for the 70 witness programs, `out/factored-machine.scm` for the eight-bit machine and `out/learned-transfer.scm` for the compiled transfer code shared by the two questions.

## The game

A register holds an unknown value. Start with any **set** of possible values. A program rotates the bits right, swaps the low two bits, or overwrites the low bit with the OR of the low two. The language includes nondeterministic choice and loops. A query asks whether **some** execution can end in a chosen goal set.

```scheme
(define p (learn-machine (register-machine 3 #f)))
(learned-facts p)                ; ((170) (204 rotate) (240 rotate rotate))
(ask p 2 '(rotate))              ; #f
(ask p 2 '((repeat (rotate))))   ; #t
```

Masks encode sets of points. The number 2 here means the singleton set {1}, since bit 1 is set. The default goal is the set of odd register values. Rotating 1 right once gives 4. Repeating zero or more times includes the original 1.

The learner receives a goal mask and named relations. Each row maps one opaque point to a set of possible successors. There are no supplied register features. The masks 170, 204 and 240 turn out to pick out exactly the values with bit 0, 1 and 2 set respectively. The lists after each mask are executable witnesses. The [tests](test-research.ss) also permute point numbers, rename the instructions and reverse their traversal order.

The [block interpreter](lisp/research/analyze.scm) runs both the original and the learned machines. It interprets `either` by union and `repeat` by adding successors until the set stops growing. A finite set of points guarantees termination on well-formed finite blocks.

## Two ways to look at the same table

Imagine a Boolean table. Each row is a possible initial point. Each column is a future program. A cell is true if that future can reach the goal from that point. There can be infinitely many programs.

**Read down the columns.** Start with the goal, the test for the empty program. Prepending an instruction takes a preimage. If a new column is a union of previous columns, skip it and all the work that would follow from it. Every preimage distributes over union. To check coverage, union every available mask contained in the candidate and compare with the candidate. The [guest learner](lisp/research/learn.scm) also retires early columns that became redundant later. It stops with an error if the accepted-fact budget is exceeded. The default budget is 256.

An input set gets one bit per retained column, true when the set intersects that column. The [lowering pass](lisp/research/lower.scm) expresses the preimage of each test in terms of the retained tests and transposes these dependencies into another forward machine. This machine uses exactly the same data format as its input.

**Read across the rows.** Each input point now has a finite signature of answers. A signature might be the union of several smaller signatures even when no column can be eliminated. The [second pass](lisp/research/factor.scm) applies the [same union test](lisp/research/retarget.scm) to rows. It constructs a machine with one bit for each surviving row generator. To advance a generator, run its signature through the first machine and decompose the result into generators again. This pass sees only the learned machine and its input signatures.

### Why the gap grows

Change the goal to “at least one of the low half of the bits is set.” With eight bits the first test is the OR of bits 0 through 3. Rotations and swaps generate every permutation, so all 70 choices of four bits occur. The OR instruction can grow a test by adding a bit. Every larger disjunction is a union of four-bit tests. None of the four-bit tests can be built from the others.

A row for a value with several bits set is the union of the rows for its individual set bits. The one-bit rows are distinct and none contains another. These are precisely the generators that survive. For even width *w*, the number of tests is the central binomial coefficient C(*w*, *w*/2), and the number of row generators is *w*.

| Register bits | Concrete points | Retained tests | Row generators | Learning work | Factoring work |
|---:|---:|---:|---:|---:|---:|
| 2 | 4 | 2 | 2 | 11,750 | 6,368 |
| 4 | 16 | 6 | 4 | 97,577 | 29,023 |
| 6 | 64 | 20 | 6 | 1,141,801 | 127,567 |
| 8 | 256 | 70 | 8 | 15,505,752 | 594,062 |
| 10 | 1,024 | 252 | 10 | 239,612,393 | 2,848,894 |

**A lower bound for eight bits.** For any initial set, take the bitwise OR of all its members. This mask determines which four-element subsets it intersects. When at most four bits are on, every missing bit occurs in some disjoint four-element subset. The failed tests therefore recover the mask exactly. When five or more bits are on, every test succeeds. There are 1 + 8 + 28 + 56 + 70 + 1 = **164** distinguishable cases. All occur as singleton inputs. Any fixed-width exact summary for these queries needs at least eight bits. This counts dynamic state, excluding shared code and tables.

For example, 31 and 63 are distinct eight-bit codes. Every four-bit test accepts both. The eight-bit representation can carry those different codes through a join while still providing exactly the right answers. The first pass has a canonical signature for each observable case. The second allows several codes for one case.

## Applying the system to its output

Three separate mechanisms are at work.

1. The self-applicable specializer evaluates `(mix mix-source mix-source)`. That compiler generator consumes the [transfer interpreter](lisp/research/transfer.scm). The resulting compiler specializes a fixed machine into a guest program that accepts a dynamic instruction and state. The block and its loop bounds remain unknown.
2. The learner can analyze its own output. With the original low-bit goal the 256-point machine becomes an eight-point machine. Running discovery on it again takes 97,892 work units and yields identical machine data. With the low-half goal the two passes make the round trip **8 → 70 → 8** in 3,816,532 and 158,697 units. These are two different passes. Repeating them from the same source will pay that cost again.
3. A previously learned domain can answer new questions. If the new goal is a union of retained columns, only the final decoder changes. For the eight-bit low-half goal this costs 874 units. Relearning inside that domain gives exactly the same 70-test machine as starting from 256 concrete points, at about one quarter of the guest work. Reusing the existing eight-bit transitions directly skips that second search altogether.

```scheme
(define original (learn-machine (register-machine 8 #f)))
(define small (compact-machine original))
(define target (cons 15 (cdr small)))   ; observe any of four low bits
(define tests (learn-machine target))
(length (learned-facts tests))           ; 70
(define back (factor-machine tests))
(equal? target (factored-machine back))  ; #t
(= (encode-state tests 31) (encode-state tests 63)) ; #t
```

The learner, lowering, factorization, migration, compiler generation and block execution all run in the guest. Chez constructs the example relations, orchestrates the stages, measures work and checks proofs. The larger Scheme discovery dispatcher still runs in the host. The learner is given finite relations, a may-reachability observation and a union-based representation family. A [later experiment](BRANCHES.md) derives those relations from a restricted fragment of ordinary recursive Scheme.

## What got faster?

The control search retains every distinct backward test. The pruned search skips unions. For the original low-bit goal, permutations and OR can generate every nonempty disjunction. The control finds 2^w − 1 tests. In this traversal the pruned search accepts just *w*.

| Bits | Control tests | Accepted after pruning | Control search work | Pruned search work | Lowering work |
|---:|---:|---:|---:|---:|---:|
| 2 | 3 | 2 | 5,805 | 5,107 | 6,643 |
| 3 | 7 | 3 | 22,730 | 11,830 | 15,457 |
| 4 | 15 | 4 | 87,257 | 25,895 | 33,945 |
| 5 | 31 | 5 | 339,982 | 56,518 | 73,699 |
| 6 | 63 | 6 | 1,354,275 | 125,704 | 161,993 |
| 7 | 127 | 7 | 5,429,710 | 281,410 | 358,377 |
| 8 | 255 | 8 | 22,044,591 | 637,127 | 801,597 |

The query below starts with {1} and explores an arbitrary number of rotations and swaps, then performs one OR. All four executions answer true.

```scheme
((repeat ((either (rotate) (swap)))) copy-or)
```

| Low-bit analyzer | Interpreted transfer | Compiled transfer | One-time transfer compilation |
|---|---:|---:|---:|
| Original, 256 rows | 432,062 | 124,758 | 213,645 |
| Learned, 8 rows | 20,234 | 6,810 | 7,557 |

The combined reduction is **63.4×** for that query. For the low-half question, the compiled 70-test version costs 22,059 units and its factored version costs 6,810.

One unit is a [guest CEK transition](lisp/profile.ss) or one additional unit charged by the [collection and bitmap operations](lisp/collections.ss). These counts exclude host construction, validation, encoding of the initial set and file I/O. They do not model every big-integer operation or predict wall time. Generating the compiler generator costs 2,471,361 and generating the transfer compiler costs another 16,775. Including those, search, lowering and compilation, the learned low-bit route first breaks even on the tenth identical query against plain interpretation under this model.

There is an exponential gap in **representation size** here. The original table already has 2^w rows per instruction. The second pass still consumes the large intermediate result. The [direct discovery experiment](DIRECT.md) now avoids building that intermediate table on this family. It also tests a packet router with a quadratic number of input points.

## What survives a restart?

The [fresh-process replay](replay-research.ss) loads only the core runtime and machine. It resumes a saved closure containing the learned analyzer and an initial summary, and feeds it three different future blocks. Separately, the [migration experiment](lisp/research/migrate.scm) asks whether a saved summary alone can support a richer language with the same numbered concrete points.

```scheme
(define old (learn-machine (register-machine 3 #f)))
(define new (learn-machine (register-machine 3 #t))) ; add AND
(migrate-state old new 1)     ; (ok 1)
(migrate-state old new 3)     ; (ambiguous 6 8 (both))
(separate old 6 8)            ; #f
(separate new 6 8)            ; (both)
(ask new 6 '(both))           ; #f
(ask new 8 '(both))           ; #t
```

Mask 6 describes {1, 2}. Mask 8 describes {3}. Both have the same old code, 3. The old language can ask if either bit might be set. AND exposes whether both can be set **in the same value**. The number of observable classes among the 256 input sets rises from 8 to 19. Exactly four of the eight old codes have a unique translation.

For saved code *c*, collect all points whose old singleton signature is contained in *c*. Their union is the largest compatible past, provided it encodes to *c*. Otherwise the code is unreachable. For each new test, remove all points satisfying it. If this changes the old code, the new test must be true. If no compatible point satisfied it, it must be false. Otherwise both histories are possible. The program shrinks the two examples and returns them with a distinguishing word. This decides migration for each saved summary without enumerating all subsets. It does not rewrite arbitrary closure images.

## Why the checks cover arbitrary future blocks

The [independent verifier](research-lab.ss) reconstructs each witness by preimage. It checks the input encoding, observation and every primitive transition on every singleton. All transition relations and the encoding distribute over union, so the equations hold for every set. They extend to sequences by composition, choices by union and loops by the increasing union of finite iterates. Conversely, different signatures supply a concrete word separating the inputs. Equality of signatures therefore characterizes agreement on every future block.

The factored machine has a separate proof. Decoding its input must yield the original signature. Decoding after each step must agree with stepping after decoding, and the goals must agree after decoding. The checker verifies these laws on every generator, including those used in unreachable combinations. Different codes may decode to the same signature.

The [test suite](test-research.ss) checks all 1,024 two-point machines with two arbitrary relations and all initial-set pairs. It also compares four guest execution paths to a concrete worklist interpreter on 3,648 block/input cases. Other tests cover altered certificates, all 256 candidate goals on the three-bit example, all migration codes in both directions, empty goals, invalid programs and search limits.

## Where this fits

The use of union generators has a history. Denis, Lemay and Terlutte study [prime residual languages](https://journals.sagepub.com/doi/10.3233/FUN-2002-51402). Myers, Adámek, Milius and Urbat develop [canonical automata from join-irreducible elements](https://www8.cs.fau.de/ext/milius/publications/files/mamu_tcs15.pdf). Our table has a family of possible initial points and a selected observation. The connection is the decomposition of future behavior by union. This experiment makes that decomposition executable inside our Lisp and tests what happens to specialization, repeated analysis and saved state.
