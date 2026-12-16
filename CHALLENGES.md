# How far does plain recursion get us?

Run **`make challenges`** for the scorecard, **`make collections`** for the
data structure and analysis tests, or **`make explore`** for the examples
below. **`make test`** runs both suites and checks for regressions.

For the separate 100-program benchmark, see [the arena](ARENA.md).

The [20 programs](challenges/manifest.ss) are local exercises. The compiler
gets only the source. The driver keeps the task names, input generators,
expected answers and growth targets separate. This is a development suite.
Two of the optimizations below came directly from studying its misses.

## What counts as a win?

**20 of 20** programs compiled, agreed with the reference on the test cases
and met their measured growth targets. **19 of 20** also used less work than
the original on the same input. Unsupported tasks stay in the denominator.

| Exercise | Shared size | Original work | Generated work | Target |
|---|---:|---:|---:|---|
| Edit distance | 7 | 6,182,832 | 11,755 | Quadratic |
| Two Sum, existence with target 9 | 32 | 23,898 | 7,552 | Linear |
| Count mismatched positions | 128 | 9,640 | 13,768 | Linear |
| Batch frequencies | 128 | 891,812 | 57,636 | Linear |
| Count inversions | 32 | 28,762 | 3,850 | n log n |
| Subset sum, target 13 | 10 | 80,863 | 1,254 | Linear on the test family |

[All measurements](challenges/baseline.scm) are saved as rows of
`(name result target shared-size original generated (work32 work64 work128))`.
A fresh run writes `out/challenges.scm`. The [regression check](test-challenges.ss)
flags missing tasks, changed targets, lost passes and lost shared-size wins.

The [driver](challenges.ss) runs both programs on the guest CEK machine.
Work counts machine transitions plus charges for collection operations,
including trie reads, sixteen slots per copied node, bucket comparisons
and characters hashed. Range operations charge for visited nodes and
eight fields per rebuilt AVL node. Bitmap work scales with 64-bit words. A batch includes building the index and answering
all n queries. Compilation, input construction and the bit cost of large
integer arithmetic are outside the metric. These counts measure a model
of execution. They do not predict wall-clock time.

For each supported program, the driver compares small examples directly
with the original, including all 169 pairs of words of length at most two
over a three-element alphabet for the grid tasks. It checks larger cases
against separate answer functions. Both doublings from 32 to 64 to 128
must cost at most 2.3× for linear, 2.7× for n log n or 4.6× for quadratic.
A growth pass is evidence on these inputs, never a proof of complexity.
For example, edit distance uses disjoint inputs here. On identical inputs
the naive program takes only the diagonal and can win.

## How did Two Sum get a set?

[Read the source](challenges/two-sum.scm). For each element it searches
the rest of the list for a complement. There is no set in the input.

```scheme
(define two (discover (read-one "challenges/two-sum.scm")))
(pretty-print (membership-program two))
(guest-result (guest-call (membership-program two) '(1 4 5))) ; #t
(guest-result (guest-call (membership-program two) '(4 4)))   ; #f
```

The [analysis](lisp/structural/membership.ss) derives three equations for
the helper. An empty list gives false, a key hit gives true, and a miss
returns exactly the previous answer. That describes membership. A fold
can therefore carry the answer and a set of keys in the tail. It probes
the set **before** inserting the current key so an item cannot match
itself. The target and the expression for the complement come from
the user program. The timed family has n distinct integers starting at
10, forcing every search in the original to fail after a full scan.

The [mismatch counter](challenges/mismatches.scm) exposed another problem.
It consumed both lists together, yet the first compiler filled an entire
rectangle. At size 128 that took 2,516,166 transitions. The compiler now
recognizes a single diagonal dependency and walks just that path. The
result meets the linear target but still costs more than the original.

The last two misses from the original run now pass.
[Inversions](challenges/inversions.scm) derives a sum over keys strictly
below a threshold. [Subset sum](challenges/subset.scm) derives translations
of the set of reachable arguments. On nonnegative whole shifts and a small
target it uses a bitmap. Signed and fractional cases have a sparse fallback.
[See how both transformations generalize](ARENA.md#what-the-compiler-learned).

## Collections in the guest language

Arrays, hash tables and sets are persistent. An update returns a new
value. The old value remains usable, including in a saved closure.

```scheme
(guest-result
 (start '(let ((a (make-array 4 0))
               (b (array-set a 2 99))
               (h (hash-put (empty-hash) "x" b))
               (s (set-add (empty-set) "x")))
           (cons (array-ref a 2)
                 (cons (set-has? s "x")
                       (array->list (hash-get h "x" a))))))) ; (0 #t 0 0 99 0)
```

| Kind | Operations |
|---|---|
| Array | `make-array`, `array?`, `array-length`, `array-ref`, `array-set`, `array-push`, `list->array`, `array->list` |
| Hash table | `empty-hash`, `hash?`, `hash-size`, `hash-has?`, `hash-get`, `hash-put`, `hash-remove` |
| Set | `empty-set`, `set?`, `set-size`, `set-has?`, `set-add`, `set-remove` |

[Arrays](lisp/collections.ss) use zero-based indices and a sparse radix
tree with 16 links per node. Lookup and path copying take logarithmic
time in the length. Hash tables and sets take exact rational, string,
boolean or interned symbol keys. They use eight levels of a deterministic
32-bit hash and check equality inside collision buckets. Long buckets
can make lookups linear. The third argument of `hash-get` is an eagerly
evaluated default. This API lives in the untyped guest language. The
separate scalar type checker has no collection types yet.

## What can the abstract interpreter prove?

```scheme
(collapse-under '(array-length xs) '((xs array 50))) ; 50
(collapse (core '(let ((a (array-set (make-array 8 7) (random 3) 99)))
                   (array-ref a 5)))) ; retains the draw and write, returns 7
(component (analyze '(array-ref (array-set (make-array 8 7) (random 3) 99) 0))
           'interval) ; (7 . 99)
```

The random index is between 0 and 2. Position 5 is untouched. Position 0
could hold either value, so the interval domain gets bounds of 7 and 99.
The [collection domain](lisp/domains/collections.ss) tracks lengths, a
default value and up to 32 explicit entries. It distinguishes known
absence from a present key with an unknown value, tracks sizes when it
has a complete map and weakens facts when writes could overlap. The
specializer retains uncertain reads and possible bounds errors.

The [index compiler](lisp/structural/index.ss) can also use these structures.

```scheme
(define counts (discover (read-one "examples/frequency.scm")))
(guest-result (guest-call (index-batch-program counts)
                          '(1 2 1 0 1) '(0 1 2 3))) ; (1 3 1 0)
(guest-result (guest-call (index-batch-program counts 4)
                          '(1 2 1 0 1) '(0 1 2 3))) ; (1 3 1 0)
```

By default it builds a persistent hash table. Supplying a width of 4
promises that all derived keys and queries are integers from 0 through 3,
so it can address an array directly. Both versions preserve query order.
