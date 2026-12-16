# Can Mix turn backtracking into a single scan?

**Yes, with the lab's recursive analysis.** Specializing the interpreter
with Mix removes its regex dispatch but preserves the backtracking.
The existing [recursion pass](lisp/domains/recursion.ss) then discovers
a fixed set of answers to compute for each suffix. That's where the
algorithm becomes linear in text length for a fixed compiled pattern.

The surprising result is that five very different searches produced
**identical Scheme code**. The demo checks the generated syntax with
`equal?` in both the guest and native backends.

## Try it

```sh
make regex       # compare five execution stages and save two Chez matchers
make regex-test  # also check the interpreter, compiler and stream against an oracle
make regex-repl  # enter the lab with the compiler loaded
```

In the REPL, try one text in two pieces. The pattern is known before
any text is supplied. You can reuse the same prefix with different tails.

```scheme
(define p (compile-regex "(a|aa)*b"))
(regex-match? p "aaaaab")                      ; #t
(regex-match? p "aaa")                         ; #f
(define prefix (regex-feed p (regex-initial p) "aaa"))
(regex-finish? p (regex-feed p prefix "ab"))   ; #t
(regex-finish? p (regex-feed p prefix "bb"))   ; #f
(equal? (regex-scheme p) (regex-scheme (compile-regex "a*b"))) ; #t

(pretty-print (resumptions-source (regex-plan-staged p))) ; backtracking Scheme
(pretty-print (plan-report (regex-plan-fold p)))           ; discovered recurrence
(pretty-print (regex-scheme p))                            ; standalone Chez
(regex-match? (compile-regex "a*b" 'search) "xxaaabyy")   ; #t
```

The [parser](lisp/regex/parse.ss) accepts literal Unicode characters,
concatenation, grouping, alternation, `*`, `+`, `?`, empty alternatives,
and `.` for any one character including newline. Escape punctuation with
a backslash. The default is a Boolean whole-string match. The optional
`'search` mode allows any prefix and suffix. Groups have no captures.
Anchors, bracket classes, counted repeats, backreferences and lookaround
are outside this little language. The lab makes no claims about the
behavior of a production regex engine.

## Where the work goes

Try matching `a*a*b` against a list of n copies of `a`. There is no final
`b`. For each length i chosen by the first star, the second tries every
length from 0 through n − i. That leads to (n + 1)(n + 2)/2 attempts to
match the last character. After staging, the same choices are still there.

| n | Interpreter | Mix + linking | Recursive discovery | Finite suffix fold | Forward stream |
|---:|---:|---:|---:|---:|---:|
| 32 | 373,133 | 63,273 | 8,916 | 2,729 | 2,614 |
| 64 | 1,387,917 | 243,209 | 17,716 | 5,385 | 5,174 |
| 128 | 5,346,701 | 953,289 | 35,316 | 10,697 | 10,294 |

The interpreter and Mix columns approach four times the work per
doubling. The three other columns roughly double. The following
comparison varies the source pattern on the same family of inputs.

| Pattern | Mode | Naive growth on aⁿ | n | Interpreter | Mix + linking | Forward stream |
|---|---|---|---:|---:|---:|---:|
| `a*b` | Full | Θ(n) | 128 | 81,148 | 12,989 | 10,294 |
| `a*a*b` | Full | Θ(n²) | 128 | 5,346,701 | 953,289 | 10,294 |
| `a*a*a*b` | Full | Θ(n³) | 32 | 4,483,294 | 819,941 | 2,614 |
| `(a\|aa)*b` | Full | Fibonacci | 20 | 38,041,409 | 4,642,348 | 1,654 |
| `(a*)*b` | Full | Θ(2ⁿ) | 12 | 6,448,886 | 436,191 | 1,014 |
| `a*b` | Search | Θ(n²) | 128 | 5,368,920 | 950,857 | 8,630 |

The five full matches describe the same language. The two-way choice
consumes one or two characters, giving a Fibonacci recurrence. The nested
stars can split a run into any ordered sequence of nonempty pieces.
Searching for `a*b` at every offset repeats a linear scan, unlike the
whole-string version. All six generated programs scan once.

[The driver](regex.ss) counts transitions of the [same guest machine](lisp/profile.ss)
on the same lists of character codes. These are matching costs. They
exclude parsing, compilation, verification and conversion of strings to
lists. The demo reports compile-and-check time separately. On one Chez
10.0.0 run that cost about 1.3 ms for `a*a*b` after loading the lab.
A direct match can win on short texts or an early mismatch. For example,
the original literal matcher can reject after one character while the
generated loop keeps reading.

## How much did we have to teach it?

1. **Write a backtracking interpreter.** The [matcher](lisp/regex/matcher.scm)
   keeps a stack of pending expressions, tries alternatives in order and
   guards against a star repeatedly matching nothing at one position.
   It's an ordinary recursive Scheme definition. The [staging pass](lisp/meta/stage.ss)
   tries each argument as the static configuration. It infers which calls
   keep the text cursor and which consume one character. Running that
   same recursion on the guest machine gives the baseline.
2. **Specialize a family of entry points.** The lab's compiler generator,
   `(run (mix mix-source mix-source))`, makes a compiler for one static
   configuration. A new [generic linker](lisp/resumptions.ss) gives each
   pending configuration an integer label. Each `again` consumes one
   character and calls the matching label. Interning labels lets the
   compiler finish on cycles. The running program can still call the same
   label at the same position many times.
3. **Discover a dynamic program.** Pass the resulting recursive Scheme
   straight to [`discover`](lisp/structural/discover.ss). It asks which
   answers for the old tail suffice to compute the answer after prepending
   a character. It closes that set and checks the empty input and the
   one-step equations. The generated right fold computes each answer
   once per character. No syntax rule simplifies adjacent stars.
4. **Forget distinctions.** The existing [finite analysis](lisp/domains/finite.ss)
   splits characters into classes, discovers reachable Boolean tuples
   and merges tuples with identical future behavior. For `a*a*b`, four
   Boolean answers become three suffix classes.
5. **Read left to right.** The new [streaming pass](lisp/forward.ss)
   starts with the suffix classes that accept. If a prefix currently
   accepts the set S of suffixes, appending c gives the set of classes
   q for which push(c, q) belongs to S. That's exactly the preimage
   question our [guest representation learner](lisp/research/learn.scm)
   already answers. After the last character we test whether the class
   of the empty suffix belongs to the set. The checker verifies every
   transition and the two boundary conditions.

Steps 2 and 5 apply to other interpreters and finite right folds. The
tests also stage a small interpreter that alternates symbolic modes.
Mix, the recursive analyzer and the existing finite analyzer were
unchanged. Staging inference currently covers binary first-order
definitions with a single list cursor and statically computable recursive
configurations. Ambiguous divisions are rejected. The [self-optimization
experiment](META.md) also infers staging for the analyzer's instruction
interpreter and uses the results to prove facts about pairs of regexes.

## An exponential number of states in one register

Try `.*a` followed by 31 dots. Is the 32nd character from the end
an `a`? The right fold needs 34 classes. A left-to-right deterministic
matcher needs at least 2³² distinguishable states. Take any two different
32-character histories over `a` and `b`. Choose a position where they
differ. Appending the right number of characters moves that position
to exactly 32 from the end and separates the histories.

We can represent all those states without listing them. For more than
eight suffix classes, or if explicit search runs out of fuel, the
[bit analysis](lisp/forward-bits.ss) starts with one Boolean per class.
It proves which bits stay constant, removes them, and groups the
remaining copies by displacement. For this program it keeps 32 bits
and emits the following guest update and final test.

```scheme
(lambda (s0)
  (lambda (item)
    (+ (bits-and (* s0 2) 4294967294)
       (if (= item 97) 1 0))))
(lambda (s0) (bit-member? s0 31))
```

Each character shifts the history left, keeps 32 bits and inserts one
bit for whether this character was `a`. The checker compares the
proposed bit sources with every suffix transition. The proof covers all
bit patterns, including those never reached by the tests.

## Limits and reproduction

The linear bound is in text length **for a fixed successfully compiled
pattern**. Pattern size affects specialization, the number of classes,
the work per item and the size of the generated code. A symbolic bit
representation avoids one particular forward table explosion. Earlier
stages can still be expensive. The parser caps expanded syntax at 512
nodes, the linker caps configurations at 63 and the guest compiler has
a two-million-step budget. An unsupported front end or failed recursive
analysis declines compilation. If finite discovery alone fails, the
checked suffix fold remains available for batch use. Its guest version
uses a linear continuation stack. The standalone Chez backend traverses
a string directly. Streaming is available when finite discovery succeeds.

[The tests](test-regex.ss) compare an independent set-of-end-positions
semantics against the interpreter, linked Scheme, suffix summaries,
streaming and native code. They also check all 512 histories for a
nine-bit delay, malformed patterns, invalid certificates and fallback.
[Fresh-process replay](replay-regex.ss) loads `out/regex.scm` and
`out/regex-lookback.scm` without the compiler, checks a million-character
input and takes six different continuations from a saved scanner.

For background on the difference between exploring paths and tracking
states, see [Russ Cox's account of Thompson matching](https://swtch.com/~rsc/regexp/regexp1.html).
The specific question here is which intermediate program lets our
existing Scheme optimizer find that change in complexity.
