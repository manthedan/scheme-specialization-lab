# When the specializer helps build its own optimizer

Run **`make reflect`** to replay the experiment, **`make extra`** for the new 40 programs or **`make arena CHALLENGE=daily-warmer`** to see the source, the derived predicate and the generated stack program. The [time complexity report](COMPLEXITY.md) covers all 160 exercises.

## What actually ran on itself?

The original [two-stage specializer](mix.scm) accepts its own source. The newer [discovery dispatcher](lisp/structural/discover.ss) and its search procedures are host Scheme and cannot yet be fed to that specializer as a whole. This experiment connects the two by expressing a real part of discovery in the smaller language.

In the following example, the compiler generator is produced once. Giving it the semantics of order tests produces a compiler for those tests. The new stack analysis uses that compiler.

```scheme
(define gen-body (mix mix-source mix-source))
(define generate (run gen-body))
(equal? (generate mix-source) gen-body) ; #t
(define compile-order (run (generate order-language)))
(compile-order '(< wanted value)) ; (< (car x) (cdr x))
```

The fixed point above is literal equality of generated source in this experiment. It verifies a specific bootstrap. It implies neither optimality nor that another round will invent an algorithm. The mechanism is the [Futamura projections](https://www.jstage.jst.go.jp/article/jssst/21/5/21_5_343/_article/-char/en). The [supercompilation literature](https://www.microsoft.com/en-us/research/publication/supercompilation-by-evaluation/) also studies controlling unfolding and recognizing repeated computations. Our structural searches still rely on explicitly implemented families of candidate representations.

## A compiler inside a proof

In Daily Temperatures, the original function searches the remaining readings for the first one warmer than today's. For a fixed comparison P, a later reading F can be forgotten when a nearer one N arrives and both conditions hold.

1. F fails the current test P(N,F).
2. Every possible future query Q that would accept F would also accept N.

If both hold, N always wins by proximity. The rule is transitive along a sequence of removals. A future query that would have accepted anything discarded must first encounter a surviving replacement. This justifies the generated stack. Each item enters once and leaves at most once, even if one particular query pops the entire stack.

The [order interpreter](lisp/structural/order.scm) accepts order-only comparisons of two exact numbers and Boolean conditionals. A predicate on two numbers has just three cases, below, equal and above. The compiler evaluates the residual test on representatives of all three. The [proof checker](lisp/structural/forget.ss) then looks for a counterexample among 27 assignments of three ranks to Q, N and F. Every possible ordering with ties has a representative, so this is exhaustive for the admitted language. It would be unsound to do the same for arbitrary arithmetic. The pass rejects offsets such as a five-degree margin.

For equality, Q = 0, N = 1, F = 0 breaks the implication. N cannot use F, but a future zero needs that farther zero. For a strictly warmer reading, any F no warmer than N is safely hidden by N. For a different-value query a nearer identical copy hides the farther one. The latter case came out of the same proof without requiring a strict order.

The [test](reflect.ss) checks all eight Boolean functions on the three order cases. Seven pass the implication. It checks all 364 lists of length zero through five over three values for each accepted predicate, giving 2,548 comparisons against naive first-hit searches. It separately checks the syntax emitted through the different specialization routes. The finite list tests exercise the code generator. The ordering argument justifies the pruning rule for all lengths.

## What gets faster?

These are transitions of the guest CEK machine, with identical inputs and equivalent results at each stage. Production discovery caches the generated order compiler as a host procedure. The guest replay makes the individual stages measurable.

| Operation | General route | After the relevant stage is built |
|---|---:|---:|
| Generate the order compiler | 480,619 | 12,830 |
| Compile the strict comparison | 6,781 | 210 |
| Evaluate the three order cases | 516 | 87 |

Bootstrapping the generator costs 2,471,361 transitions. Reproducing its own source from that generator costs 66,231. For a cold one-off comparison, it is cheaper to interpret three cases directly. Reuse changes the economics. The measured compiler-generation saving of 467,789 per run would cover bootstrap on the sixth comparable generation, assuming equal workloads and excluding storage and loading.

The asymptotic improvement comes from the dominance proof. The self-application removes repeated work in carrying out parts of that analysis. On 48 descending readings, the original Daily Temperatures computation used 69,746 work units and the generated one used 11,308. Its worst case changes from quadratic to linear.

## Compiling the discard proof itself

The second half of [the experiment](reflect.ss) goes one step further. Fix the domain of order predicates and the discard law, leave the predicate's three truth values unknown. At generation time, evaluate the reference proof search at every leaf of a binary decision tree. Whenever both children give the same result, remove that test. Keep the actual failing triple as a result, so pruning cannot erase the explanation. This step is a separate prototype. The production pass still checks the rank triples directly.

The self-generated compiler generator takes a second [interpreter](lisp/structural/certificate.scm), this time for those decision trees. Its compiler turns the reduced tree into this residual Scheme body. The list x describes whether a candidate below, equal to or above the query is accepted.

```scheme
(define (counterexample x)
  (if (cadr x)
      (if (car x) #f (if (caddr x) #f '(0 1 0)))
      #f))
(counterexample '(#f #t #f)) ; (0 1 0)
(counterexample '(#f #f #t)) ; #f
```

The residual program says something quite precise. **Equality alone is the only one of these eight relations that makes the proposed pop unsafe.** If equal values never match, the very first test already settles the question. The checker no longer needs to inspect the other two entries in that case.

The checker returned exactly the same answer, including the witness, for all eight inputs. Executing the reduced tree through its interpreter took 1,508 guest transitions in total. Running the residual checker took 254. These figures exclude tree construction and compiler generation. They compare two executions of the same decision tree, not the host proof search. Precomputing the entire truth table is feasible here because the domain is tiny. For b independent Boolean facts, naive enumeration requires 2ᵇ leaves.

## What remains open

The [next experiment](OBSERVATIONS.md) implements a finite version of both
questions below. Its guest learner prunes its own backward search, produces
another machine it can analyze, and finds a smaller representation by
factoring the table of answers. The general Scheme cases remain open.

- **Specialize the analysis for a family of programs.** Fix the grammar and representation candidates, leave the user's recurrence dynamic, and measure compilation work separately from residual execution. The output would be a reusable optimizer for that family.
- **Analyze the optimizer's own search.** If two partial candidates imply identical future observations and one never costs more, discard the other. That would apply the same forgetting principle to compiler states. It requires a proof about every remaining search continuation and a termination policy. None of the current scores assume this works.

The key distinction is what becomes static. Knowing the interpreter gives a compiler. Knowing the proof rules could give a dedicated analyzer. Knowing the analyzer's future observations might let it discard parts of its own search. The order-test compiler and the experimental decision-tree compiler both run through the self-applicable core. Discovery of the stack algorithm and construction of the proof tree still happen in host Scheme.

## Evaluation history

| Corpus | Programs | Passed growth and correctness | Also cheaper at shared size |
|---|---:|---:|---:|
| [Original examples](challenges/baseline.scm) | 20 | 20 | 19 |
| [First expansion before tuning](challenges/first-pass.scm) | 100 | 69 | 63 |
| [First expansion after first tuning](challenges/after-100.scm) | 100 | 85 | 78 |
| [First expansion with safe forgetting](challenges/arena-baseline.scm) | 100 | 87 | 80 |
| [Second expansion](challenges/extra-baseline.scm) | 40 | 26 | 24 |

Only the latest run on each distinct corpus counts toward the 160. The [second compiler snapshot](challenges/history/extra-compiler.sha256) was taken before writing the 40 new tasks. They use the existing checker and growth thresholds. Seven of ten [neighbor searches](challenges/arena/neighbors.scm), nine of ten [schedules](challenges/arena/schedules.scm), eight of ten [combined queries](challenges/arena/combinations.scm) and two of ten [additional problems](challenges/arena/open.scm) passed. The tasks were written with the language in mind. They form a development benchmark, not a random sample of a coding platform.

Among the original hundred, only next-greater-sum and daily-warmer gained a plan from this rule. Histogram area, trapped rain and stock span remain open. Returning a first match, accumulating an area between barriers and counting every element until a boundary impose different proof obligations.
