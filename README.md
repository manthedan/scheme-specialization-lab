# Scheme Specialization Lab

**[What can an optimizer learn about its own execution?](PAPER.md)**

Read the working paper on self-application, interpreter towers and the
discovery of smaller representations. Run `make self-optimize` to put a
compiler generator under two interpreters, remove the layers, then run
a guest optimizer on its own code and on the generator.

## The closure is the program

What if loading a saved closure were a compilation step? Its code and most of
its environment are already known. Only the argument is missing.

## Quick start

Install Chez Scheme and GNU Make. The examples have been tested with
Chez Scheme 10.0.0. If your executable has another name, pass its path
with `make demo SCHEME=/path/to/scheme`.

```sh
make demo          # Specialize a program, save it and reload it
make sudoku        # Solve a puzzle and check uniqueness
make explore       # Open the Scheme lab
make test          # Run the full test suite
```

Generated programs, reports and checkpoints go in `out/`. Run `make report`
to build the interactive challenge report. The optional `make asm` target
also needs a C compiler.

## Experiments

Run **`make sudoku`** to [solve a puzzle from pairwise conflicts](SUDOKU.md).
The compiler recovers the 27 rows, columns and boxes. **`make sudoku-x`**
adds the diagonals. **`make sudoku-bench`** measures what those groups save
and generates a standalone Chez solver.

Run **`make branches`** to [derive a counting loop from exponential
Scheme recursion](BRANCHES.md). The compiler discovers interchangeable
arguments, checks joint facts about each path and combines polynomial
updates across branches. Try **`make explore`** and evaluate
`(plan-report (discover (read-one "examples/three-boxes.scm")))`.

Run **`make direct`** to [discover the small machine before enumerating
its future tests](DIRECT.md). The guest Lisp recovers eight hidden bits
from an opaque register and 64 from a packet router. **`make direct-compare`**
runs the earlier learner under the same search budget.

Run **`make research`** to watch an abstract interpreter learn an eight-bit
representation, expand it into 70 future tests and recover the same eight
bits. [Explore the proof and the saved states that survive a language change](OBSERVATIONS.md).
Use **`make research-repl`** to try the examples.

[Compare naive and generated time complexity for all 160 Scheme programs](COMPLEXITY.md).
Run **`make report`** for a searchable version with source and generated code.
Run **`make extra`** for the latest 40 challenges or **`make reflect`** to
[see the self-generated compiler used in a safe forgetting proof](REFLECTION.md).

**Start with `make worlds`** for the full experiment. Save the specializer
mid-self-application, restart it, then use its generated compiler on a saved
continuation. Run **`make explore`** to play with time, files, replay,
typed captures, interpreter towers and automatic differentiation.
[Open the walkthrough](WORLDS.md).

Run **`make arena`** for 100 additional coding challenges. Compare the
first run with the tuned compiler, or use **`make arena CHALLENGE=increasing-subsequence`**
to see the source, the derived range maximum and the generated Scheme.
[Explore all 100 programs and the scoring rules](ARENA.md).

Run **`make challenges`** to score 20 naive Scheme programs on correctness,
growth and work saved. Run **`make collections`** to try persistent arrays,
hash tables, sets and the abstract interpreter that reasons about them.
[See how Two Sum gets a set and inspect the scorecard](CHALLENGES.md).

Run **`make structural`** to derive a rolling-row dynamic program from
naive edit distance, reuse unchanged subtrees after an edit and turn
recursive scans into persistent indexes. [Inspect the compiler and try
all three](STRUCTURAL.md).

Run **`make recursive`** to compile exponential Scheme recursion into
a linear dynamic program and discover when a counter can be replaced
by a finite-state machine. [Try the recursive examples](RECURSION.md).

Run **`make domains`** to derive a streaming variance program from its
definition, discover two auxiliary sums for an index-weighted query,
and turn the generated state into a new abstract domain.
[Try the nine standard domains and their discovery algorithm](DOMAINS.md).

Run **`make pairs`** for a quadratic-to-linear example. Both lists can
grow, and only the scoring function is fixed. [Follow the derivation and
try a saved stream](OPTIMIZING.md#change-the-exponent-while-the-static-input-stays-fixed).

Run **`make optimize`** to compare unfolding, interval analysis, sharing
of pure recursive calls and a specialized substring scanner.
[Explore the optimizations and their costs](OPTIMIZING.md).

Run **`make upgrade`** to see how a replacement scanner can use future
input to resolve missing history, and how many bits a checkpoint needs
to support a known family of upgrades. [Try the experiment](OPTIMIZING.md#can-a-new-program-inherit-a-past-it-never-saw).

## The original projection lab

Run `make demo` with Chez Scheme and GNU Make. The demo writes to
`out/`, then starts a **fresh
process** that loads the native Chez object and regenerates the program
from the saved closure. Use `make test` to also test a second language.

## Try the three projections

Start `make repl` and paste these forms. The suffix `-source` matters here.
`mix` is a running procedure. `mix-source` is the S-expression that defines
its body. Similarly, `interpret` runs the interpreter and `interpreter` is
its source. Every result of specialization is a unary body. `run` wraps
one in a lambda with a recursive binding and asks Chez to compile it.
The guiding equation is that `((run (mix P s)) x)` gives the same answer
as running the original two-input body `P` on `s` and `x`.

```scheme
(define p (compose (affine 3 1) (affine 2 5)))
(interpret p 4)                             ; 40

(define code (mix interpreter p))            ; 1. A program
(pretty-print code)                          ; (+ (* '3 (+ (* '2 x) '5)) '1)
((run code) 4)                               ; 40

(define compiler (mix mix-source interpreter)) ; 2. A compiler
(equal? ((run compiler) p) code)               ; #t

(define generator (mix mix-source mix-source)) ; 3. A compiler generator
(equal? ((run generator) interpreter) compiler) ; #t
(equal? ((run generator) mix-source) generator) ; #t
```

That last equality is a fun extra. The generator regenerates its own
source body. The projections require equivalent behavior. Identical syntax
is a stronger property of these examples.

Try changing the input to the **generated compiler** without regenerating it.

```scheme
(define (floor-at k)
  (freeze (k) (lambda (n) (if (< n k) k n))))
(define clipped ((run compiler) (compose (floor-at 10) (affine 2 1))))
(pretty-print clipped)
(map (run clipped) '(0 4 5 6))               ; (10 10 11 13)
```

## Where the interpreter goes

The specializer in [mix.scm](mix.scm) is itself written in the little
two-stage Scheme subset it accepts. [lab.ss](lab.ss) gives each source
body two arguments, `s` known now and `x` supplied later. Ordinary execution
ignores the staging annotations. During specialization they tell `mix`
what to do.

| Form | During specialization |
| --- | --- |
| `cond`, selectors, predicates, `assq`, `cons` | Compute with known data. |
| `(walk new-s)` | Re-enter the body on new static data, keeping the same input. |
| `(lift v)` | Insert a known value as a quoted literal in the output. |
| `(later op ...)` | Build code for an operation, including a run-time `if`. |
| `(loop new-x)` | Emit recursion with a new input, starting at the original static root. |

Find this clause in the specializer.

```text
[(eq? (car s) 'walk) (loop (walk (cadr s)))]
```

When specializing an interpreter, the inner `walk` works out which subtree
to visit and `loop` specializes the interpreter there. When specializing
**the specializer**, that subtree depends on a program we haven't received
yet. The `loop` survives as recursion in the compiler. Look in
`out/compiler.scm` for the resulting calls. There is no call to `mix`.

As a small experiment, swap `later +` for `later -` in a copy of the
interpreter in the REPL. Generate another compiler and see what changed.

```scheme
(define (swap tree)
  (cond [(and (pair? tree) (eq? (car tree) 'later) (eq? (cadr tree) '+))
         (cons 'later (cons '- (cddr tree)))]
        [(pair? tree) (cons (swap (car tree)) (swap (cdr tree)))]
        [else tree]))
(define other ((run generator) (swap interpreter)))
(pretty-print ((run other) p))              ; (- (* '3 (- (* '2 x) '5)) '1)
```

## How far it goes

- [interpreter.scm](interpreter.scm) interprets pure unary closures with
  numbers, lexical variables, binary `+`, `-`, `*`, `<`, `if`, and calls to
  captured unary closures. `freeze` records the body and explicitly named
  bindings as data. An argument is delayed with its caller's environment.
  This gives call-by-name semantics and can duplicate code. See the two
  occurrences of the affine expression in `clipped`.
- Use trusted, well-formed examples. The lab evaluates generated Scheme.
  It assumes acyclic captures, terminating static walks and correct staging.
  There is no binding-time inference or general Chez heap serializer.
- [test.ss](test.ss) also generates a recognizer compiler. Static recursion
  unrolls a known alphabet. Dynamic recursion scans an unknown stream.
- `make asm` uses [word.ss](word.ss) and a C compiler to show actual assembly
  in `out/word.s`. This optional backend implements integer `+`, `-`, `*`
  modulo 2^64. The main demo uses Chez arithmetic, including exact rationals.

For the separation between the generated compiler and the machine-code
backend, see [Futamura, Figure 1](https://static.aminer.org/pdf/PDF/001/006/665/partial_evaluation_of_computation_process_an_approach_to_a_compiler.pdf#page=2).
For a much more ambitious self-applicable Lisp specializer, see
[Jones, Sestoft and Søndergaard on MIX](https://www.cs.tufts.edu/comp/150FP/archive/neil-jones/mix-partial-evaluator.pdf).
