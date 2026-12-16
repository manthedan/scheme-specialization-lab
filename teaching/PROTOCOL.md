# Teaching from old failures

Select three cases from the 27 archived failures before developing the teacher.
Use equal-sum splits, second greater, and odd-length subarray sum. This is a
deliberate sample of repeated suffix queries. The other 24 count, including
unrelated algorithms. The archive and problem descriptions were already
known. This is a reuse test on a fixed corpus, not a blind benchmark.

The teacher gets three Scheme definitions. It searches a bounded language
of representations, checks proposals against the empty and prepend cases
and exports data. No scoring examples, task identifiers, reference answers
or input profiles go into synthesis. No external model calls.

Freeze the software before the first scoring run. In another process,
without loading the search procedure, try the saved library on all 24.
Require a fresh applicability check at every use. Compare with the unmodified
compiler and with no learned rules. Keep all declines, all failures, and any
programs that get slower. Run three more ablations, each with a different
teaching example removed. No compiler changes or new lessons after scoring.

A win must be a previous miss, agree with the reference on the archive
samples, shared input and both 32/64/128 sweeps, meet the existing per-task
growth target on both sweeps, and be cheaper in guest work on the original
shared input. Report generated plans and growth separately. Preserve raw
work, the library, proposals, evidence and outcomes. Test the compiler with
corrupt lessons, generated-code replay and extra inputs separately.

A separate comparison arm uses the frozen synthesizer directly on each
other program, from scratch. Run it independently of the library score.
Do not save or reuse those candidate lessons. This distinguishes precision
gains from simply caching search work. A source that synthesizes nothing
earns no plan in this arm either.
