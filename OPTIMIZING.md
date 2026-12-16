# When specialization changes the algorithm

Run `make optimize` for the measurements or `make explore` for the REPL.
`collapse/basic` keeps the original unfolding strategy. `collapse` adds
interval propagation and sharing of checked pure calls. A third experiment
adds a finite-state specializer for one search algorithm.

## Know a set of possible answers

```scheme
(define source (read-one "examples/ranges.lisp"))
(define t (core (expression (check source))))
(pretty-print (collapse/basic t))
(pretty-print (collapse t))
(define suspended (advance (start-core t '())))
(pretty-print (specialize-rest suspended))
```

The draw is unknown but its reply contract gives an exact integer in
[0, 5]. The outer test asks whether twice the draw is below 11. The
interval [0, 10] proves that. Inside the arm where the draw is below 3,
the tighter interval [0, 2] proves another test. Four conditionals reduce
to one. The draw still happens exactly once.

[The abstract domain](lisp/intervals.ss) contains closed integer intervals
and an unknown element. Addition, subtraction and multiplication propagate
bounds. Comparisons return true, false or unknown. A conditional narrows
bounds on each path, then joins their results with the smallest enclosing
interval. The analysis is local to specialization. It does not iterate loop
invariants to a fixed point. Unknown types, unsupported expressions and
unbounded values lose precision conservatively.

Try multiplying a draw by zero, then do the same for a numeric input.

```scheme
(pretty-print (prepare '(* (random 6) 0) '()))
(pretty-print (prepare '(* (input "a") 0) '()))
```

The draw's result becomes zero, but its event survives. The second product
stays in the program because `Num` admits inexact numbers and NaN. The
first component of `prepare` gives conservative **source** effects. Inspect
the residual code for remaining requests. For a suspended random draw,
the residual argument must meet the same bounds as a reply to `answer`.

## Turn an exponential tree into a linear sequence

[The source](examples/sequence.lisp) is ordinary double recursion. Its
index is known, its two seeds are unknown, and its recursive function
has no effects. The checker records the inferred arrow on the core
function. [The specializer](lisp/stage.ss) caches completed calls by
closure identity and exact integer argument. Each computed expression
gets one residual binding that future calls can reuse.

```scheme
(define seq (read-one "examples/sequence.lisp"))
(define term (core (expression (check seq))))
(pretty-print (collapse term))
(define seeds (world 8 '() 0 '(("a" . 2) ("b" . 5))))
(measure (start-core term '()) seeds '+)               ; (898 18383 232)
(measure (start (collapse/basic term)) seeds '+)       ; (898 2344 232)
(measure (start (collapse term)) seeds '+)             ; (898 189 11)
```

Each triple gives the result, evaluator transitions and additions. At
index 12, unfolding saves recursion overhead but leaves all 232 additions.
Sharing leaves 11. For index n ≥ 2 the shared version performs n − 1
additions. This counts arithmetic operations, independent of operand size.

Tables are local to a residual block. An arm cannot reuse a name defined
only in its sibling. Two closures with different seeds have separate
tables. Effectful recursive functions and untyped functions get no automatic
sharing. In particular, a reflective interpreter can add tracing to otherwise
pure arithmetic, so the optimization uses directly checked function metadata
and does not assume it survives arbitrary interpreter layers.

## Compile a matcher for one pattern

```scheme
(define find-it (compile-search "aaab"))
(map find-it '("ab" "aaaaab" "aaac"))                 ; (#f #t #f)
(define automaton (specialize-search "aaab"))
(pretty-print (vector-ref automaton 1))               ; live suffixes as bytes
((measured-scanner automaton) "aaaaaab")              ; (#t . 7)
```

[The guest matcher](examples/search.lisp) retries one byte later on a
mismatch. It exposes one extra detail when the text runs out, returning
the suffix that could still match if more text arrived. A full match
returns #t. All earlier starts have already been disproved.

For `aaab`, imagine the machine has seen `aaa` and the next byte is `a`.
The guest retries on `aaaa` and ends with `aaa` again. The compiler turns
that repeated situation into a self-loop. The generated scanner consumes
one new byte without rereading any of the previous three.

[The search specializer](lisp/search.ss) interns each reachable suffix and
runs the guest on it plus one representative byte. A byte absent from the
pattern represents all such bytes because the guest tests only equality
with pattern bytes. The result is a dense deterministic finite automaton
over UTF-8 bytes. The generated Scheme contains no interpreter or search
routine from the lab. `make optimize` runs it again in fresh Chez.

For 2,048 copies of `a` and a pattern of m − 1 copies followed by `b`:

| Pattern bytes | Comparisons to build table | Naive byte comparisons | Scanner transitions |
| ---: | ---: | ---: | ---: |
| 4 | 47 | 8,183 | 2,048 |
| 8 | 255 | 16,335 | 2,048 |
| 16 | 1,663 | 32,543 | 2,048 |
| 32 | 12,031 | 64,575 | 2,048 |

These are operation counts, not speed ratios. The naive worst case is
O(nm) in text and pattern length. With a fixed table the scan is O(n),
one transition per byte until a hit. If m is treated as a constant, both
are linear in n. Table construction can be expensive because it uses the
naive matcher on prefixes. The emitted table uses 256 entries per pattern
byte. The demonstration keeps prefix lists for inspection and converts
the text to UTF-8 up front.

This is a domain-specific way of deriving a scanner. The suffix protocol
and state enumeration are deliberate staging choices. The general interval
analysis does not discover KMP on arbitrary source. For the classic result
and a derivation with linear preprocessing, see [Consel and Danvy](https://www.sciencedirect.com/science/article/abs/pii/0020019089901130)
and [Ager, Danvy and Rohde](https://www.brics.dk/RS/04/40/BRICS-RS-04-40.pdf).
For the theoretical connection between specialization and abstract
interpretation, see [Cousot and Cousot](https://cs.nyu.edu/~pmc309/COUSOTpapers/POPL02.shtml).

## Can a new program inherit a past it never saw?

Run `make upgrade`, or try this in `make explore`.

```scheme
(measure (start '(+ 2 3)) #f '+)           ; (5 12 1)
(define plan (plan-upgrade "ab" '("aab")))
(upgrade-bits plan)                         ; 1
(recover plan 1 0 '())                     ; (waiting (1 2) 0)
(recover plan 1 0 (bytes-of "a"))          ; (ready 2 1)
(recover plan 1 0 (bytes-of "b"))          ; (conflict 1)
(ask-past plan 1 0 (bytes-of "b"))         ; (ended-with? (97 97))
(upgrade-bits (plan-upgrade "ab" '("aab") '("aa" "bb"))) ; 0
```

The first line counts a guest result, transitions of [the CEK machine](lisp/machine.ss),
and completed applications of the chosen primitive. [The profiler](lisp/profile.ss)
does not count compilation, host instructions, or answering an external request.
For example, the curried addition has a partial application which takes steps
but does not count as an addition.

[The experiment](lisp/upgrades.ss) considers a live substring scanner paused
before its first hit. Its old state is the **only** saved fact. The new
scanner should answer whether its pattern has occurred at the checkpoint
and after each subsequent byte, just as if it had run from the beginning.
Earlier match positions, timestamps and side effects are outside this model.

The planner follows all allowed complete input records until no new tuple
of scanner states is reachable. It groups replacement states by old state.
The histories it retains are synthetic witnesses, independent of the actual
stream. The optional record vocabulary restricts the past at the checkpoint.
The default permits any byte. Future bytes are unrestricted.

For an untagged save, `recover` takes the old state and a zero-based target
index. It returns the unique new state and number of bytes consumed as soon
as the possibilities converge. It stops at the first observable disagreement.
If a hit crosses the checkpoint, the future supplies the end of the pattern,
so `ask-past` can generate a yes/no question about the missing suffix.
The answer would have to come from retained information or an external
source. That bit resolves the disputed observation. Further observations
could require more information.

For **planned** upgrades, `update-tag` maintains a local index into the old
state's bucket, beginning at `upgrade-entry`. `decode-tag` yields all target
states. With k distinct tuples in the largest bucket, the minimum fixed-width
tag is ceil(log2 k) bits. Two different tuples disagree in some scanner.
Finish its longer matched prefix to force a hit where its shorter prefix
cannot yet match. If one has hit already, the empty suffix separates them.
Thus no tag can identify both tuples. The local index achieves the bound.
This counts logical bits per save, excluding shared tables and encoding
overhead. The product of arbitrary scanners can grow exponentially.

For the theory behind distinguishing future inputs, see the
[Myhill–Nerode theorem](https://web.stanford.edu/class/archive/cs/cs103/cs103.1256/guide_to_myhill_nerode).
Related ideas include [synchronization of finite automata](https://www.mathnet.ru/php/archive.phtml?jrnid=rm&option_lang=eng&paperid=10005&wshow=paper)
and [complements of database views](https://cs.uwaterloo.ca/~david/cs848/background/constant-complement.pdf).

## Change the exponent while the static input stays fixed

Run `make pairs`. The known input is a scoring function of two numbers.
Both lists are unknown and can grow without bound. The requested result
is the **sum** of all scores. Returning every score separately would
already require a quadratic number of outputs for equally sized lists.

```scheme
(define k '(* (- x y) (- x y)))
(pretty-print (polynomial-terms k))    ; ((1 2 0) (-2 1 1) (1 0 2))
(pretty-print (mix sum-interpreter (polynomial-terms k)))
(define score (compile-pair-sum k))
(score '(1 3) '(4))                   ; 10
```

In [pair-sums.ss](lisp/pair-sums.ss), symbolic evaluation of the scoring
function produces triples of coefficient, degree of x and degree of y.
This is an exact representation for this restricted language. The rule
that changes the algorithm is distributivity. For each triple (c, i, j),

    sum over all x,y of c x^i y^j  =  c (sum over x of x^i) (sum over y of y^j)

The staged interpreter encodes that law. The original `mix` walks the
known terms at compile time and leaves calls to `moment` for the unknown
lists. It also works via the second Futamura projection.

```scheme
(define compiler (run (mix mix-source sum-interpreter)))
(equal? (compiler (polynomial-terms k))
        (mix sum-interpreter (polynomial-terms k))) ; #t
```

With lengths m and n, the nested implementation evaluates m × n scores.
For this fixed polynomial the generated version performs three scans of
each list and three additions to combine terms. Its addition count is
3(m + n) + 3. Both versions do the same linear input validation. The
demo counts calls to binary + in the two Chez programs, excluding setup,
validation and arithmetic inside expt. It also checks the exact answers.
For fixed degree and term count the total number of arithmetic operations
is linear. Bit costs depend on the numbers. Expanding arbitrary polynomials
can itself be expensive, and small inputs can favor the direct program.

### A different meaning of moment

The residual program can look up maintained sums instead of scanning lists.
`pair-summary` discovers which powers each side needs. For this kernel each
list needs its count, sum and sum of squares. A new item changes just one
side. The number of operations per update and query is independent of the
history length for a fixed kernel.

```scheme
(define q (compile-pair-query k))
(define sx (pair-insert (pair-insert (pair-summary k) 'x 1) 'x 3))
(define saved (pair-insert sx 'y 4))
(map q (list saved (pair-insert saved 'y 2) (pair-insert saved 'y 5)))
; (10 12 30)
```

The demo serializes the kernel and its six sums, then restores them in a
fresh process. A new kernel can query the same summary if all powers it
needs are present. This measure of state size counts scalars, not bits.
The input language permits exact rational constants, x, y, and binary
+, - and *. The restriction rules out effects and rounding-sensitive
reassociation. This transformation is specific to the all-pairs sum.
An ordinary partial evaluator has no general rule for discovering it.
