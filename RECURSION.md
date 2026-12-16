# From plain recursion to a dynamic program

Run **`make recursive`** to see the compiler derive updates, compare
interpreter counts, minimize two state machines and restore a saved
closure. Use **`make explore`** for the examples below.

For two moving list arguments, binary trees and keyed lookups, see
[Let the recursive calls choose the state](STRUCTURAL.md).

## The input is ordinary Scheme

Pick numbers from a list to maximize their sum, with no two adjacent
positions chosen. Taking nothing is allowed. Here is the entire
[original program](examples/nonadjacent.scm).

```scheme
(define (best xs)
  (if (null? xs)
      0
      (max (best (cdr xs))
           (+ (car xs)
              (if (null? (cdr xs)) 0 (best (cddr xs)))))))
```

Both options run at every nonempty list. At length 20 this costs 17,710
calls to `max`. The same file runs directly in Chez and serves as input
to the compiler.

```scheme
(define p (incrementalize (read-one "examples/nonadjacent.scm") 'cons))
(summary-basis p)
; ((call (best) 0) (if (empty 0) 0 (call (best) 1)))
(summary-updates p)
; ((max s0 (+ item s1)) s0)
(verified-updates? p)                            ; #t
(define xs '(2 4 8 1 3))
(best xs)                                       ; 13
(guest-result (guest-call (summary-program p) xs)) ; 13
(define state (summarize p xs))
state                                           ; (13 11)
(summary-push p 10 state)                        ; (21 13)
```

The first slot is the answer on the current list. The second is the
answer after skipping its first element, with zero for an empty list.
These **two numbers** suffice for every future prepend.

To see why the second slot is necessary, compare the histories `(5)`
and `(5 4)`. Both score 5. Prepending 10 changes their scores to 10 and
14 respectively. Keeping just the score would erase that distinction.

### Where did the second slot come from?

[The compiler](lisp/domains/recursion.ss) begins with the requested
observation `best(xs)`. Substitute `(cons item xs)` for its argument
and unfold the function one step. The tail becomes the old list.

```scheme
; (max (best xs)
;      (+ item (if (null? xs) 0 (best (cdr xs)))))
```

The first call is already available. The conditional is an expression
about the old list alone. Prepending an item to *that* expression
reduces it to `(best xs)`. So the compiler adds the whole conditional as
one slot and updates it with the old answer. All dependencies now close.
Neither the source nor the compiler supplies a table of dynamic programming
problems. Slot selection is heuristic, and different programs can expose
different amounts of reuse.

The generated arithmetic also runs on abstract values. An unknown draw
in [0, 5] cannot beat the 10 in the middle, even with the extra 1.

```scheme
(specialize-summary p '(cons (random 6) '(10 1)))
; (let ((v1 (random 6))) 10)
```

### What changed in cost?

Both columns count transitions of the same [CEK interpreter](lisp/profile.ss)
for one complete call on a list of ones. Both include the guest call and
readout. Synthesis, host setup and serialization are outside the count.

| Program | Items | Original | Generated |
|---|---:|---:|---:|
| Nonadjacent sum | 12 | 28,989 | 1,312 |
| Nonadjacent sum | 16 | 199,080 | 1,728 |
| Nonadjacent sum | 20 | 1,364,901 | 2,144 |
| Longest positive run | 32 | 27,306 | 4,544 |
| Longest positive run | 64 | 104,762 | 9,024 |
| Longest positive run | 128 | 410,202 | 17,984 |

The first call tree obeys a Fibonacci recurrence. The generated program
evaluates one update per item. [Longest positive run](examples/longest-run.scm)
rescans every suffix in the all-positive case. Its discovered state holds
the longest run and the positive prefix length. Both generated programs
do linear work in the unit-cost arithmetic model.

[The trading example](examples/trades.scm) takes a different route. Its
helper takes a Boolean indicating whether an item is already held.
Discovery retains the value of the remaining list under *both* possible
starting conditions. It computes both next values from the old pair.

`summary-program` is a right fold in the guest, so a batch traversal
uses a linear continuation stack. `summary-push` consumes one item and
a fixed number of slots. Numbers can grow in bit length. To process a
pre-existing list in order use `summarize`, which performs a right fold.

## When can the compiler forget the exact number?

[This program](examples/three-positive.scm) counts all positive elements
and asks whether the count is at least three. The first pass discovers
an unbounded integer counter. Ask for a second pass.

```scheme
(define raw (incrementalize (read-one "examples/three-positive.scm") 'cons))
(define machine (finite-summary raw))
(finite-predicates machine)
; ((truth s0) (< s1 3) (< s1 2) (< s1 1))
(finite-state-count machine)                     ; 4
(finite-witness machine 0 1)                     ; (1 1)
(summarize machine '(1 2 3 4 5 6))               ; (3)
```

[Predicate discovery](lisp/domains/predicates.ss) works backward.
To answer whether the new count is below three after a positive input,
ask whether the previous count was below two. Continue with one, then
zero. The compiler establishes nonnegativity by induction over every
possible input cell. The last question is therefore always false.

| Current state | Add a nonpositive item | Add a positive item | Answer now |
|---:|---:|---:|:---|
| 0 | 0 | 1 | No |
| 1 | 1 | 2 | No |
| 2 | 2 | 3 | No |
| 3 | 3 | 3 | Yes |

The four states mean zero, one, two and at least three positives. The
witness `(1 1)` is a shortest sequence of pushes separating states 0
and 1. It produces different final answers even though both states give
the same answer today.

[The next query](examples/double-negative.scm) asks whether the list
contains two adjacent negative items.

```scheme
(define adj (finite-summary
             (incrementalize (read-one "examples/double-negative.scm") 'cons)))
(list (finite-reachable-count adj) (finite-state-count adj)) ; (4 3)
(finite-witness adj 0 1)                                    ; (-1)
```

Four combinations of the answer and the first item's sign are reachable.
Once a pair has appeared, the sign no longer matters. The two accepting
combinations merge. [Partition refinement](lisp/domains/finite.ss) repeats
until equal answers and equal successor classes agree for every possible
input. The resulting machine is minimal for the readout under prepend.

The demo saves a closure holding a state ID and the generated transition
and readout code. [The replay process](replay-recursive.ss) needs only
the guest core and evaluator. It tries three futures from one snapshot.

## A boundary you can prove

[Equal counts](examples/balanced-count.scm) asks whether the number of
positive items equals the number of nonpositive items. The first pass
discovers a signed counter and a Boolean. The finite pass reaches its
predicate limit and rejects the request. The first plan still works.

```scheme
(define balance (incrementalize (read-one "examples/balanced-count.scm") 'cons))
(summary-read balance (summarize balance '(3 -1 0 2))) ; #t
```

There is a separate mathematical reason no fixed finite machine works
here. For any two different counts m and n, take lists of m and n
positive numbers. Prepending m zeros balances exactly the first list.
That gives infinitely many pairwise distinguishable histories. In
general, exhausting the search budget alone proves nothing about whether
some other representation exists.

## Supported language and checks

* [The front end](lisp/domains/recursive-source.ss) accepts a function
  `define`, a `begin` of function definitions with the unary entry last,
  or the guest's unary `rec` and `lambda` forms with optional helper
  bindings. Scheme `let` is parallel, guest `let` is sequential.
* Inputs are finite proper lists of exact rationals. Results are exact
  rationals or Booleans. The subset includes guarded list projections,
  `if`, two-expression `cond` clauses with a final `else`, Boolean
  connectives, scalar bindings, comparisons, binary arithmetic
  (`+`, `-`, `*`), `max` and `min`. The generated code runs in the
  untyped guest. The front end checks its own scalar and suffix types.
* Use `null?` or `pair?` guards before `car` and `cdr`. Self-calls
  must consume at least one list cell. Helpers may inspect the same
  list. Additional arguments must specialize to a bounded collection of
  literal configurations. There are limits of 64 configurations and
  64 slots, plus budgets for expression size and static arithmetic.
  Arbitrary effects, dynamic accumulators and general mutual recursion
  are outside this fragment.
* `finite-summary` is optional. It handles Boolean readouts over
  Boolean and integer slots. Incoming items must occur in comparisons
  with rational literals. The cuts divide the entire rational line
  into open intervals and singletons on which each comparison is constant.
  Supported counter preimages include constant shifts, branches, minima
  and maxima. The limits are 16 cuts, 64 predicates and 256 reachable
  tuples. Unsupported preimages fail explicitly.
* The recursive checker evaluates each empty-list witness on the guest.
  It substitutes old observations for slots in the update and compares
  that term to one symbolic unfolding. This checks the factorization
  and trusts the source translation and unfolding rules. The finite
  checker additionally simulates the generated guest code on every
  reachable tuple and input cell and checks the final partition.
  [The tests](test-recursive.ss) compare the original Chez examples,
  guest programs, individual slots, generated folds and streaming updates.
