<p align="center">
  <img src="assets/lisp-shoggoth.png" width="274" alt="Mixie, a grinning green Lisp alien with purple shoggoth tentacles, holding a smiley mask and a lambda flag">
</p>

<h1 align="center">Scheme Specialization Lab</h1>

<p align="center">
  <strong>What happens when you feed an optimizer its own source code?</strong>
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="GUIDE.md">Guide</a> ·
  <a href="reports/README.md">Reports</a> ·
  <a href="TIERS.md">220 challenges</a> ·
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

**[194 of 220 recursive programs](reports/tiers/REPORT.md)** passed the
correctness and growth checks and used less guest work. Three new wins
came from asking which recursive calls could share an answer. The
[search procedure](lisp/derived/refine/choose.scm) is itself a recursive
Scheme program. When the compiler ran on that procedure, it found a
dynamic program for choosing the keys of other dynamic programs.
[See the code, the counterexamples and where it loses](reports/refinement/REPORT.md).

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

## Can a compiler keep using what an AI taught it?

We developed two analyses on 20 recursive Scheme programs, froze the
compiler, then generated 80 unseen programs. Without another model call
the compiler sped up **65 of 80**, including all 20 that combined the
ideas for the first time. The programs share a known grammar. On 27
unrelated older misses it gained **zero** new wins.

[Read the 20/80 experiment](TRANSFER.md) ·
[Inspect every result](challenges/transfer/first/SCORES.md) ·
Replay with **`make transfer`**.

## Can the compiler automate the teaching step?

We gave a symbolic teacher **three of the 27 old failures**. It searched
for representations, checked their update equations and saved four
reusable rules. A fresh process applied those rules to the other 24.
Five programs passed the growth checks and four used less work. Direct
synthesis found the same five programs, taking more time to compile them.

[See what transferred and why stock span lost](TEACHING.md) ·
Run **`make -f teaching/Makefile teach`**.

## Can the analyzer improve its own proofs?

Run **`make meta`**. We give the lab's abstract interpreter a million
work units to decide whether two regexes can ever accept the same string.
It runs out. The lab then analyzes the interpreter's own loop, generates
a version that visits each new fact once, and finishes in **636,636**
units including the guest analysis that found the dependencies.

There's a shorter proof too. Given two separate transition tables, the
lab discovers **three shared classes** that explain why the languages
never overlap. [See the proof, the 98-character counterexample for a
nearby pair, and the cost of learning](META.md).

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
| [Apply counterexample-guided search to its own selector](REFINEMENT.md) | `make refinement-test` |
| [Discover when a value can be forgotten](LIFETIMES.md) | `make lifetime-test` |
| [Find a two-ended layout for sliding windows](WINDOWS.md) | `make windows-test` |
| [Derive a monotone stack from ordinary list expressions](DOMINANCE.md) | `make dominance-test` |
| [Try the 20 new Hard challenges](TIERS.md) | `make tiers COHORT=new TIER=hard` |
| [Turn five backtracking regexes into the same three-state scanner](REGEX.md) | `make regex` |
| [Save a computation halfway through self-application and resume it in another process](WORLDS.md) | `make worlds` |
| [Turn naive edit distance into a dynamic program that keeps one row](STRUCTURAL.md) | `make structural` |
| [Infer Sudoku's rows, columns and boxes from pairwise conflicts](SUDOKU.md) | `make sudoku` |
| [Discover eight hidden bits without building a table of 70 questions](DIRECT.md) | `make direct` |
| [Remove two layers of interpretation and run an optimizer on its own code](PAPER.md) | `make self-optimize` |

[Browse every experiment](GUIDE.md) or run `make test` for the core suite.
Use trusted inputs. The lab evaluates generated Scheme.

## How general is it?

The compiler wins on **194 of 220** [LeetCode-style programs](TIERS.md).
That includes 55/67 Easy, 97/108 Medium and 42/45 Hard. On the shared
inputs 101 wins used at least 10× less guest work and 23 used at least
100× less. These are measured work ratios on a visible development set.

| Program | Original work | Generated work | Ratio |
| --- | ---: | ---: | ---: |
| [Edit distance](examples/edit-distance.scm) | 6,182,832 | 11,755 | 525.97× |
| [Distinct subsequences](challenges/tiers/hard.scm#L34) | 745,738 | 5,835 | 127.80× |
| [Adjacent-swap edits](challenges/tiers/hard.scm#L124) | 1,404,632 | 12,147 | 115.64× |
| [Tree cameras](challenges/tiers/hard.scm#L60) | 408,771 | 5,482 | 74.57× |
| [Histogram area](challenges/arena/beyond.scm#L9) | 109,634 | 16,882 | 6.49× |

[See the largest reductions, losses and progress by tier](reports/tiers/REPORT.md).
Run `make reports` to regenerate the tables. For a single program,
`make tiers CHALLENGE=histogram` prints the input, inferred order,
candidate list programs and emitted Scheme.

The [60 newer programs](TIERS.md#the-new-60) account for 52 wins, including
three from saved lessons. An earlier Easy problem exposed a 234× slowdown.
The compiler now [proves when one path is enough](STRUCTURAL.md#when-one-path-is-enough),
cutting the cost from 1,331,142 to 4,350 work units. Try `make demand-test`.

[Browse all 220 results](challenges/tiers/SCORES.md) or run
`make tiers-test` to reproduce them.
Use `make report` for an interactive view of the original 160.

The specializer and a small optimizer can process their own code.
Much of the machinery that discovers new representations still runs in
host Scheme. [The working paper](PAPER.md) asks how much of that machinery
we can turn loose on itself.

---

Meet **Mixie**, the Lisp shoggoth named after [`mix`](mix.scm). He descends
from [Conrad Barski's public-domain Lisp alien](https://www.lisperati.com/logo.html).
[Watch him float through the self-interpreter](assets/mixie-in-the-loop.mp4)
or [get the holographic artwork and animated rig](assets/mixie/README.md).
