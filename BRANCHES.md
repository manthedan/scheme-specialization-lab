# How 64 recursive choices became one counter

The compiler accepts [ordinary Scheme definitions](examples/three-boxes.scm) via `discover`. It reads the recursion, derives symbolic updates for a whole collection of paths, and checks the result before generating code. The input contains no transition table, annotations, bit layout or proposed summary.

The largest assignment example has 64 integer accumulators and 64 recursive alternatives per item. On 63 positive items the original is forced to visit **64^63 terminal calls**. The generated loop answered false in **8,263 guest work units**. The leaf count follows from the source. We ran the generated program on this input and compared both programs on smaller instances.

## Try it

Run **`make branches`** to generate standalone Chez Scheme, measure both execution paths, run the native comparisons and restart a saved closure. **`make branches-test`** adds differential and certificate tests. Both are included in **`make test`**. In **`make explore`** try the following.

```scheme
(define p (discover (read-one "examples/three-boxes.scm")))
(pretty-print (plan-report p))
(verified-branches? p)                            ; #t
(guest-result (guest-call (plan-program p) '(2 0 5)))   ; #f
(guest-result (guest-call (plan-program p) '(2 1 5)))   ; #t
(pretty-print (branch-scheme p 'fast-three))
```

The [driver](branches.ss) writes the scaled input to `out/assign-64.scm`, the optimized definition to `out/assign-64-fast.scm` and all eight generated functions to `out/branch-generated.ss`. In a fresh Chez REPL after the build, run these expressions.

```scheme
(load "out/assign-64-fast.scm")
(fast-64 (make-list 63 1))     ; #f
(fast-64 (make-list 64 1))     ; #t
```

## What did it discover?

The three-box input asks if one assignment of the items can make all three totals positive.

```scheme
(define (assign-three xs a b c)
  (if (null? xs)
      (and (positive? a) (positive? b) (positive? c))
      (let ((x (car xs)) (tail (cdr xs)))
        (or (assign-three tail (+ x a) b c)
            (assign-three tail a (+ x b) c)
            (assign-three tail a b (+ x c))))))
```

Give it a single positive item. Each box can be positive on some path. All three cannot be positive together. The compiler must remember what can happen **on the same path**.

1. **Extract the alternatives.** The [reader](lisp/branches/source.ss) checks that each call consumes one list cell. It records the simultaneous polynomial substitutions for the remaining arguments. The base case supplies the requested observation.
2. **Find interchangeable arguments.** The [symmetry pass](lisp/branches/symmetry.ss) swaps two arguments, renames both the inputs and outputs of each substitution, and checks that every set of alternatives and the terminal polynomial stay the same. Swaps with a common representative generate every permutation within a group.
3. **Represent joint observations.** Over nonnegative values, a sum is positive if any summand is positive. A product needs all factors positive. The [support pass](lisp/branches/support.ss) computes these conjunctions separately for each alternative before combining paths. It replaces each complete conjunction by one representative under the proven permutations. For a group of 64, a requirement on a particular set of 17 boxes becomes “at least 17 distinct boxes are positive on one path.”
4. **Close only the required observations.** Starting from all 64, each positive input can discharge one requirement. There are 65 representatives, including the empty requirement. Direct expansion by named subsets would generate 2^64 different requirements. The worklist never builds that family. Running `(discover-branches (allocation-source 64) 65)` after loading [the source generators](lisp/branches/fixtures.ss) succeeds with this hard limit.
5. **Learn a scalar representation.** The [guest learner](lisp/branches/chain.scm) follows strictly increasing masks, then proposes an integer stride for each action and a threshold for the answer. The [checker](lisp/branches/chain.ss) checks every action at every proposed level, including what happens at saturation. A failed proposal leaves the previously checked transfer machine available.

The inferred step and readout for 64 boxes are ordinary Scheme.

```scheme
(lambda (item)
  (lambda (state)
    (if (= item 0) state (min 64 (+ state 1)))))
(lambda (state) (= state 64))
```

The 65 levels are necessary for a deterministic streaming solution. For two counts i < j ≤ 64, append exactly 64 − j positive items. Only the history with j positives can accept. This proves a lower bound on distinguishable histories, independent of how the machine stores its counter.

A [test with unequal weights](test-branches.ss) adds x to one box or 2x to the other. Arithmetic exchangeability fails. The symbolic pass obtains four joint predicates. The [earlier direct learner](DIRECT.md) discovers a three-bit machine for them, and the chain learner turns it into a counter from zero to two. Here the symmetry appears only after abstraction.

### Why the symbolic checks suffice

For each representative, the checker substitutes the original argument updates into an ordinary product and sums those products across alternatives. It compares positivity of this expression with the proposed incoming edges by mutual implication. Within a proven symmetry group, implication compares the numbers of distinct variables required. Outside the groups it checks each variable. It also checks the initial tuple and final observation.

This works because taking a preimage through a set of alternatives commutes with every verified permutation. Closing the preimage of one representative under those permutations therefore gives the preimage of the entire class. A swap is tested separately for each input case. Swapping factors before multiplication would lose the distinction between needing two boxes and needing one box twice.

A [rotating window](examples/shift-window.scm) breaks these symmetries. On zero, it rotates the accumulators. On two, it exchanges the first two. On other positive inputs it rotates and may add the input to the new first position. The goal asks whether any of the low half is positive. At width 64, choosing whether to add each of 64 ones produces 2^64 distinct tuples. The compiler derives 64 positivity predicates and one always-true predicate for unconditional contributions. The scalar counter proposal fails, so the compiler uses the existing self-generated transfer compiler. No enumeration of reachable tuples is required.

## A second algebra for sums over paths

The [partition program](examples/partition-energy.scm) sends each number left or right and sums the final squared difference over all assignments. Each input doubles the number of paths. Let E be the sum of squared differences and N the number of paths. For one old difference d and an incoming number x,

```text
(d + x)² + (d − x)² = 2d² + 2x²
```

The [arithmetic pass](lisp/branches/sums.ss) substitutes both recursive calls into the observation and **adds the symbolic results before searching for new coordinates**. The mixed terms cancel. Grouping by powers of x exposes just two required polynomials, the original squared difference and 1. Summing those polynomials over histories gives the generated update.

```text
E′ = 2E + 2x²N     E₀ = 0
N′ = 2N            N₀ = 1
```

The algorithm works with arbitrary admitted polynomials. It reduces each new coefficient against previously retained rows using exact rational elimination. A nonzero remainder becomes a new coordinate. The checker substitutes all slot meanings back into the candidate updates and compares polynomial identities for every input case. This proves the initial state and the inductive step for arbitrary exact inputs in the fast path.

The [mirrored walk](examples/mirrored-walk.scm) makes the order of operations important. Its successors are p + x + p² and p + x − p². Following the first successor alone doubles polynomial degree at each depth. Combining the two children first cancels the square. The compiler discovers the sum of positions and the path count. The [subsequence program](examples/subsequence-squares.scm) needs three coordinates, the sums of squares, values and multiplicities of all partial decimal subsequences.

## Measurements

The two columns use the same guest CEK machine and collection charges, including the input check on generated programs. They exclude compilation, verification and file I/O. Work counts do not model the full cost of large integer arithmetic.

| Scheme program | Input | Recursive work | Generated work |
|---|---|---:|---:|
| Partition energy | 16 ones | 8,847,291 | 3,141 |
| Subsequence squares | 16 ones | 6,291,406 | 4,469 |
| Mirrored walk | 10 ones | 128,934 | 1,889 |
| Two boxes | 14 zeros | 1,900,482 | 1,613 |
| Three boxes | 9 zeros | 1,781,280 | 1,063 |
| Four-slot window | 2, 0, 1, 0, 0, 0 | 953 | 2,075 |
| 64-slot window | 8 ones, 32 zeros | 3,481,980 | 88,382 |

For a fixed source, the generated fast path uses a linear number of scalar operations and a fixed number of live coordinates. Exact numeric slots can grow. The four-slot example shows where short-circuiting makes the original cheaper on a small input. For the 64-slot window, 32 ones followed by 32 zeros force the original to reject all 2^32 alternatives. The compiled program rejected that input in 142,982 work units. On 10,000 ones the energy program produced the exact 10,014-bit result 10,000 × 2^10000.

The [native test](test-branch-native.ss) compares all six small source programs with exported Scheme on 7,650 input/program pairs. The [guest tests](test-branches.ss) add 2,076 exhaustive comparisons, signed and fractional fallbacks, nonclosing programs, damaged proofs and broken symmetry assumptions. A separate [restart](replay-branches.ss) restores the closure after 63 positive items. The four suffixes (), (0), (0 1) and (7) give false, false, true and true.

## Scope

The [compiler](lisp/branches/compiler.ss) accepts a pure worker and a unary wrapper with constant initial arguments. Alternatives consume the same tail. Scalar expressions use exact literals, variables and binary +, − and ×. Input cases can compare the current item with literals. Calls combine by addition or existential choice. Boolean observations use positive tests and conjunction or disjunction over nonnegative polynomials. Exact signed integers use the arithmetic fast path. The Boolean fast path requires nonnegative exact integers.

The guest program routes data outside those contracts through the original worker, which can be exponentially expensive. The standalone exports check the contract and raise an input error instead. Unsupported syntax or exhausted symbolic budgets cause a discovery miss. Symmetry and counter discovery are sufficient strategies with explicit proof obligations. General recursive Scheme remains outside the guarantee.

Chez handles parsing, symbolic algebra, symmetry detection and verification. The guest Lisp runs structural feature discovery, counter proposals, the self-applicable transfer compiler and generated programs. The exported Scheme needs only Chez. The [historical replay patch](challenges/history/first-compiler.patch) removes the new dispatcher entry when reconstructing the old compiler. Its stored checksums and benchmark scores are unchanged.
