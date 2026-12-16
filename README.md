<p align="center">
  <img src="assets/lisp-shoggoth.png" width="274" alt="A grinning green Lisp alien with purple shoggoth tentacles, holding a smiley mask and a lambda flag">
</p>

<h1 align="center">Scheme Specialization Lab</h1>

<p align="center">
  <strong>What happens when you feed an optimizer its own source code?</strong>
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="GUIDE.md">Guide</a> ·
  <a href="COMPLEXITY.md">160 programs</a> ·
  <a href="PAPER.md">Paper</a>
</p>

Give a *specializer* a program and part of its input. It does the work
it can do now and writes a new program that only needs the remaining
input. Our specializer, [`mix`](mix.scm), understands the little dialect
of Scheme it's written in, so it can specialize itself.

Give it an interpreter and a program, and it compiles the program.
Give it its own source and the interpreter, and **it builds a compiler**
for that language. Give it its own source twice, and you get a program
that turns interpreters into compilers.

## Quick start

Install **Chez Scheme** and **GNU Make**. From the repository root, run

```sh
make demo
```

The demo saves a function together with the values it captured. That's
a *closure*. This one computes `3 × (2x + 5) + 1`. The demo compiles it,
starts a fresh process, and rebuilds the program from the saved closure.
Look for these last two lines.

```text
Interpreted at 4 -> 40
Fresh process at 4 -> 40 (native), 40 (regenerated)
```

Open `out/program.scm`, `out/compiler.scm` and `out/generator.scm` to see
the three programs it wrote. If your Scheme executable has a different
name, use `make demo SCHEME=/path/to/scheme`. We tested with Chez 10.0.0.

## Try self-application yourself

Run `make repl` and paste this into the Scheme prompt. Here `mix` is a
procedure, `mix-source` is its source as a list, and `run` turns generated
code back into a procedure.

```scheme
(define generator (mix mix-source mix-source))
(define generate (run generator))
(define compile-closure (run (generate interpreter)))

(define f (compose (affine 3 1) (affine 2 5)))
(define code (compile-closure f))
(pretty-print code)                       ; (+ (* '3 (+ (* '2 x) '5)) '1)
((run code) 4)                            ; 40

(equal? (generate mix-source) generator)  ; #t
```

That last line checks something delightful. Given the source of the
specializer, the generator **reproduces its own source**, expression for
expression. [Walk through the three Futamura projections](GUIDE.md#try-the-three-projections).

## Can a program change algorithms while it's running?

Run **`make runtime`**. A recursive Scheme program explores both signs of
every number in a list. After two items, the interpreter finds two
variables that have become equal. It proves they will stay equal on
every remaining branch and replaces the rest of that search with a loop.

Then it uses two actual loop results to derive a formula for other calls
on the same list tail. The compiler generator from the first experiment
turns that formula into Scheme. In a batch of **384 distinct starting
states**, the interpreter scans the tail twice and answers the other
**382** calls with generated code.

[See the proof, timings and cases where this loses](RUNTIME.md) ·
[Read the original program](examples/coupled-walk.scm)

## Pick an experiment

| What would you like to try? | Run |
| --- | --- |
| [Save a computation halfway through self-application and resume it in another process](WORLDS.md) | `make worlds` |
| [Turn naive edit distance into a dynamic program that keeps one row](STRUCTURAL.md) | `make structural` |
| [Infer Sudoku's rows, columns and boxes from pairwise conflicts](SUDOKU.md) | `make sudoku` |
| [Discover eight hidden bits without building a table of 70 questions](DIRECT.md) | `make direct` |
| [Remove two layers of interpretation and run an optimizer on its own code](PAPER.md) | `make self-optimize` |

[Browse every experiment](GUIDE.md) or run `make test` for the full suite.
Use trusted inputs. The lab evaluates generated Scheme.

## How general is it?

Across [160 recursive Scheme challenges](COMPLEXITY.md), the compiler
generated **133** solutions that passed correctness and growth checks.
It found no transformation for the remaining 27. Of the 133 solutions,
**123** used less measured work on the shared test input. Run `make report` to explore
the source, generated code and measurements side by side.

The specializer and a small optimizer can process their own code.
Much of the machinery that discovers new representations still runs in
host Scheme. [The working paper](PAPER.md) asks how much of that machinery
we can turn loose on itself.

---

The lab mascot is a shoggoth descended from [Conrad Barski's public-domain Lisp alien](https://www.lisperati.com/logo.html).
