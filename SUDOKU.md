# How much Sudoku can the compiler infer?

Run `make sudoku` for a standard puzzle, or `make sudoku-x` for one whose
two long diagonals must also contain every digit. To try your own puzzle,
supply 81 cells in reading order. Whitespace is ignored. Both dots and
zeros are blanks.

```sh
make sudoku PUZZLE='53..7....
6..195...
.98....6.
8...6...3
4..8.3..1
7...2...6
.6....28.
...419..5
....8..79'
```

The command checks uniqueness. With more than one solution it prints one
witness and stops at the second. Conflicting clues and well-formed puzzles
with no completion both produce "No solution." Malformed inputs are errors.

## The experiment

The [source program](examples/sudoku.scm) calls an ordinary recursive
[graph colouring search](lisp/constraints/colour.scm). Its only Sudoku
knowledge is a predicate on two positions. Matching rows, matching columns
and matching boxes forbid equal digits. The input board stays dynamic.

```scheme
(define (sudoku board)
  (colour-search 81 9
    (lambda (i j)
      (let ((r (quotient i 9)) (c (modulo i 9))
            (s (quotient j 9)) (d (modulo j 9)))
        (or (= r s) (= c d)
            (and (= (quotient r 3) (quotient s 3))
                 (= (quotient c 3) (quotient d 3))))))
    board))
```

There is a useful implication hiding in that pairwise predicate. Pick
nine cells that all conflict with each other. Assigning nine distinct
digits from a set of nine must use every digit. Now the solver can ask
**where can 7 go in this group?** even when every blank still has several
possible values. If only one cell can hold 7, that placement is forced.

The [compiler](lisp/constraints/compiler.ss) recognizes the
`colour-search` call. The [finite analysis](lisp/constraints/graph.ss)
evaluates the restricted, pure predicate on all distinct ordered pairs,
checks symmetry, then searches the resulting 810-edge graph for cliques
as large as the colour set. It recovers 27 such groups. A change to
[just the rule for diagonals](examples/sudoku-x.scm) yields 29. The
diagonal example has multiple ordinary completions and a unique diagonal
completion.

Each of the 729 possible cell/digit assignments is a row in a table.
The 81 cells each need one assignment. Each of the 27 groups also needs
one assignment for each of nine digits. Those **324 obligations** are
columns. Selecting a row closes its columns and eliminates conflicting
assignments. All original conflicts are retained, even outside any
discovered group.

A separate check reconstructs the graph, validates each proposed clique
and checks every incidence and exclusion mask against the predicate.
It does not require finding every clique. A missed group costs deductions
but cannot admit an invalid colouring. The recognizer, clique implication,
[propagation and search algorithm](lisp/constraints/engine.scm) are
handwritten. The compiler infers the groups and builds the tables.
It does not infer a solver from arbitrary recursive Scheme.

## Measuring the effect

Run `make sudoku-bench`. The three columns count the same event, one
legal assignment to a previously blank cell, including work later undone.
Each run stops at the **same first solution**, checked by the benchmark.

| Puzzle | Plain row-major DFS | Propagate cells only | Propagate cells and groups | Branching nodes with groups |
| --- | ---: | ---: | ---: | ---: |
| Classic | 4,208 | 51 | 51 | 0 |
| Groups | 527,362 | 5,017 | 57 | 0 |
| Hard | 8,969 | 1,623 | 1,114 | 47 |

The classic puzzle needs only cell deductions. To isolate what groups add,
I removed clues from the same solution while keeping it solvable without
branching under the stronger rule. I selected the Groups example for a
large gap, so the numbers are illustrative. The hard puzzle still needs
guesses. These counts exclude table construction, candidate checks, mask
operations and interpreter overhead. They measure search effort, not
elapsed time. For a family of larger boards, both algorithms can still
take exponential time.

The native benchmark tabulates the same conflict predicate for plain DFS.
For the second column it keeps every edge but supplies no cliques. For the
third it uses the checked plan. In both compiled runs a singleton column
forces a move. With no singleton, the earliest unfilled cell is tried in
ascending digit order. This preserves the source's first answer even on
ambiguous inputs. The separate uniqueness query chooses a column with the
fewest candidates and can return a different valid witness. Its search
counts can therefore differ from the table.

## Inspect, save and replay

From `make explore` try the following.

```scheme
(load "lisp/constraints/sudoku.ss")
(plan-report sudoku-plan)
(map colour-members (cover-groups (vector-ref sudoku-plan 2)))
(sudoku-solve sudoku-example)
(sudoku-analyze sudoku-hard)
(guest-result (guest-call (plan-program sudoku-plan) (sudoku-board sudoku-classic)))
(plan-report (force sudoku-x-plan))
```

The solver accepts a string or flat list. The generated guest function
takes a list and returns a solved list or `#f`. The analyzer returns
`(count first-grid placements branching-nodes)`, with count capped at two.
The compiler accepts 1–256 cells and 2–16 colours. Its predicate grammar
admits two position arguments, integers, booleans, lexical `let`, boolean
operations, comparisons `=` and `<`, and binary arithmetic including
`quotient` and `modulo`. Clique discovery stops after 150,000 extensions or
1,024 groups.

`make sudoku-bench` also emits `out/sudoku-solver.ss`, a standalone Chez
file defining `solve` and `analyze` on flat lists. The same kernel runs on
the guest machine using persistent arrays and exact integer bitmaps.
`make sudoku-test` checkpoints the hard puzzle after 100,000 CEK transitions,
starts a fresh process, resumes the computation and compares its answer
with the standalone solver. It also checks bad inputs, impossible and
ambiguous boards, damaged certificates, the diagonal variant and every
partially filled three-colouring of a four-cycle.
