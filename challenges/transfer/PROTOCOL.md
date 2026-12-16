# First 20/80 trial

The generator is shared across both splits. The designer knows its grammar.
Only the training seed (2080) is available during compiler development.
Keep 10 uncontrolled extremum and 10 controlled total-score problems.
Do not use any other positive examples to develop this pass.

Freeze the code, generator and evaluator with SHA-256, then draw one random
128-bit seed. Record it before generating the 80 test programs. Keep the
first 20 distinct shapes from each stratum, including compiler failures.
Reject duplicate source text after erasing worker names and integer
literals across both sets. This filter does not inspect compiler behavior.
No edits, interactive decisions, test-set selection, or model calls during
generation or scoring. Preserve the first outcome, including any errors.

* Extrema and totals each supply 20 new draws from the development families.
* Combined supplies 20 first encounters with control-dependent extrema.
* Stretch supplies 20 draws allowing new operations such as shears,
  state products and quadratic objectives under min or max.

The baseline is the previous discovery portfolio. Run it on the same
sources. An existing plan earns no new win. For each new plan require a
valid transfer certificate, equality with a native Chez evaluation on
46 inputs, strictly less guest work than the original program on the
fixed ten-item sample, and both doublings from 32 to 64 to 128 within
2.3× on each of two periodic signals. Report the eight-item costs too.
The long runs measure growth only. The reference program is exponential.
Wall times include a separate setup measurement and do not affect scores.
Count declines, incorrect results, errors, growth misses and slowdowns in
the denominator. Show all individual results and keep generated programs
available for inspection after replay.

Separately compare the originally recorded 100 + 40 challenge results
against a full new run, including all 27 previous misses. This is a
known external check, outside the 80. These benchmarks do not measure
how a human or a model would do if asked to optimize each task directly.
