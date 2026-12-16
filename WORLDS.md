# A Lisp that can stop anywhere

Run `make worlds`. One process stops a specializer while it specializes
itself. A second process finishes it and uses the result to compile the
rest of a different suspended computation. A third checks the generator,
compiler and program against the original Futamura experiment.

Use `make explore` for the examples below. The demo writes in `out/`.
The REPL starts with the examples and deterministic worlds loaded.

## Fork a computation

[The program](examples/weather.lisp) asks for the hour, the text of a
forecast file and a numeric reading. From noon on, it also asks for a
random integer. The score is the reading squared, plus three times the
reading, plus the forecast and any random adjustment.

```scheme
(define s (advance (start (expression (check weather)))))
(inspect-state s)                          ; waiting for clock
(define am (resume (resume s 8) "2"))
(define pm (resume (resume s 18) "2"))
(inspect-state am)                         ; waiting for input "reading"
(resume am 5)                              ; (done 42)
(resume am 7)                              ; (done 72)
(inspect-state (resume pm 5))              ; waiting for random 6
(resume (resume pm 5) 3)                   ; (done 45)
```

Every state is immutable by convention. Calling `resume` twice on the same
state forks the computation. `answer` supplies a checked value and stops
immediately. `resume` also runs to the next request or result.

```scheme
(checkpoint "saved.img" am)
(define loaded (restore "saved.img"))
(pretty-print loaded)                      ; code, captures, stack
(pretty-print (specialize-rest loaded))    ; (+ (+ (* x x) (* 3 x)) 2)
(pretty-print (specialize-rest pm))        ; one random request survives
(define score (run (native-body (specialize-rest loaded))))
(map score '(5 7 10))                     ; (42 72 132)
```

Here `x` means the reply to the current request. The arithmetic backend
accepts the morning program. The evening program still needs a handler.
You can specialize the latter too, then run it on the ordinary machine.

```scheme
(define residual (core (specialize-rest pm)))
(record-run (tower-start residual 5) evening)  ; (45 ((random 6 3)))
```

The machine also pauses during pure reductions. The optional second
argument to `advance` counts individual transitions. Try inspecting the
frames in a recursive call.

```scheme
(define half (advance (start factorial) 53))
(pretty-print (inspect-state half))
(advance half)                             ; (done 40320)
(specialize-rest half)                     ; 40320
```

## Change the interpreter

[The self-interpreter](lisp/self.scm) is a program in this very Lisp.
Its environment is a function. Its two hooks decide what a literal means
and how to resolve a primitive. [The hooks](lisp/tower.ss) are Lisp
expressions too. List the layers from the innermost interpreter outwards.

```scheme
(define layered (tower polynomial '(plain plain)))
(count-steps (tower-start layered 5))       ; 69013
(pretty-print (collapse layered))           ; (+ (* x x) (* 3 x))
(count-steps (tower-start (core (collapse layered)) 5)) ; 32
(experiment '(dual plain) morning)          ; (42 . 13) and the request tape
(experiment '(trace plain) morning)         ; records arithmetic results
(experiment '(dual trace) morning)          ; trace the derivative as well
```

The counts are machine transitions for this example, not timings.
`dual` is an innermost interpretation for numeric programs. It seeds
the free variable `x` and each numeric input with tangent 1. With multiple
inputs it computes their joint directional derivative. Constants, time,
file contents and random draws have tangent zero. A comparison follows the
primal branch, so the derivative is for the path taken. At a discontinuity
that path's slope need not be a derivative of the whole function.

## Check a program before running it

```scheme
(facts (check weather))
; (Dynamic Persistent Num (needs clock read-file random input))
(facts (check '(persistent (lambda (x Num) (+ (clock) x)))))
; (Static Persistent (-> Num Num (clock) Persistent) (needs))
(pretty-print (prepare weather '(plain plain)))
```

Availability and persistence are independent. A clock-reading function
can be known and saved even though its eventual answer is unknown.
The arrow records the request made on application. `needs` is a
conservative set of possible effects of evaluating the source now.
`prepare` pairs those source facts with the generated code. Hooks such
as tracing can add new requests to that code.

The typed surface has Num, Text, Bool, Token, unary functions, sequential
`let`, `if`, and recursive functions as in [factorial](examples/factorial.lisp).
`static` requires a known value, `dynamic` defers a base value, and
`persistent` checks the result and its captures. `fresh` creates a local
identity token that can be compared with `same?`. Try these expected errors.

```scheme
(check '(static (clock)))
(check '(let ((id (fresh "connection")))
          (persistent (lambda (other Token) (same? id other)))))
```

A persistent result does not guarantee every intermediate stack is
portable. The image writer independently checks all live values. The
type checker is conservative about calls and captures. The reflective
core used for self-interpretation is untyped.

## Replay, or bring your own world

```scheme
(define run-a (record-run s morning))
(pretty-print (cadr run-a))
(replay s (cadr run-a))                     ; 42
(define other (world 18 '(("forecast" . "10")) 4 '(("reading" . 5))))
(record-run s other)                        ; 54 and a new tape
```

A tape is an ordered list of operation, payload and answer triples. Replay
checks names, paths, bounds, response types and tape length. It never asks
the live system for data. A snapshot instead stores the remaining work.
Use `live-world` explicitly for the local hour, real random draws and
read-only file access via an association list of virtual names to paths.
The second argument maps numeric input names to values.

## Under the hood

- [core.ss](lisp/core.ss) elaborates syntax to variables and five forms.
  [machine.ss](lisp/machine.ss) implements the control, environment and
  continuation machine. Only free names enter closures. Recursive closures
  rebind their own name when called, avoiding cyclic environments.
- [resume.ss](lisp/resume.ss) plugs a term through pending stack frames.
  [stage.ss](lisp/stage.ss) evaluates known data, emits remaining effects
  once in order, and emits a recursive definition on a dynamic back edge.
  It can specialize a tower without pattern matching on the self-interpreter.
- [bootstrap.ss](lisp/bootstrap.ss) expands the first lab's annotations and
  selectors into ordinary Lisp. [boot.ss](boot.ss) restores the guest
  machine with no host evaluator for generated programs. The guest finishes
  all three projections. [native.ss](lisp/native.ss) separately uses the
  original self-applicable generator to compile the pure arithmetic fragment
  with Chez. The two implementations must agree.
- `make test` checks both labs. The tests compare answers **and** event
  order, replay real and synthetic inputs, exercise rejection paths and
  specialize every intermediate state of a small closure program.

Use trusted sources and version-1 images from this lab. The format describes
guest values and stacks, not arbitrary Chez heaps. The online specializer
expects first-order data results and known operators. It has a visit budget
and can reject higher-order dynamic choices, diverging static computations
or oversized expansions. Ordinary execution can still be stepped with fuel.
