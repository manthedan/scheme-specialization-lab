# Can the search optimize its own search?

The compiler found **3 new wins among 14 previous declines**. It also compiled the Scheme procedure that chooses what to remember. With that generated procedure installed, the search rebuilt the same procedure, including its counterexamples and emitted code.

[Method and limits](../../REFINEMENT.md) · [All 220 results](../../reports/tiers/REPORT.md) · [All decisions and programs](../../reports/refinement/verified.scm) · [Self-compiled selector](../../reports/refinement/self.scm)

## Which problems changed?

We froze the [search and previous scores](../../refinement/frozen.sha256) before scoring these attempts. A separate process received only Scheme source in corpus order. The exercises were already visible during development. No problem-specific rule, saved lesson, model call, reference answer or score entered that process.

| Program | Target | n | Original | Generated | Ratio | Result or reason for decline |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| [reflect-tree](../../challenges/tiers/easy.scm#L88) | linear | 64 | 3,221 | — | — | outside pure scalar grammar |
| [prefix-repairs](../../challenges/tiers/medium.scm#L44) | n-log-n | 12 | 487,341 | 595,127 | 0.82× | growth-miss |
| [flip-to-sort](../../challenges/tiers/medium.scm#L138) | linear | 48 | 4,851 | — | — | outside pure scalar grammar |
| [merge-piles](../../challenges/tiers/hard.scm#L1) | cubic | 7 | 154,597 | 86,116 | 1.80× | win |
| [burst-chain](../../challenges/tiers/hard.scm#L11) | cubic | 6 | 123,421 | 92,485 | 1.33× | win |
| [palindrome-pieces](../../challenges/tiers/hard.scm#L23) | square | 11 | 963,334 | 122,697 | 7.85× | win |
| [increasing-paths](../../challenges/tiers/hard.scm#L116) | linear | 14 | 114,141 | — | — | unsupported recursive syntax |
| [mirror-symmetry](../../challenges/arena/trees.scm#L58) | linear | 64 | 88 | — | — | outside pure scalar grammar |
| [nearest-distance](../../challenges/arena/queries.scm#L37) | n-log-n | 64 | 318,948 | — | — | unsupported recursive syntax |
| [disjoint-sum-pairs](../../challenges/arena/pairs.scm#L44) | linear | 48 | 64,735 | — | — | outside pure scalar grammar |
| [container-water](../../challenges/arena/beyond.scm#L26) | linear | 48 | 88,922 | — | — | no substantial overlap in bounded traces |
| [longest-palindrome](../../challenges/arena/beyond.scm#L39) | square | 24 | 72,582 | 165,496 | 0.44× | no-saving |
| [longest-distinct](../../challenges/arena/beyond.scm#L52) | linear | 48 | 32,584 | — | — | outside pure scalar grammar |
| [four-sum](../../challenges/arena/open.scm#L2) | square | 14 | 170,105 | 351,760 | 0.48× | no-saving |

The full benchmark moved from **191 to 194 of 220**. All 214 other rows matched the [prior snapshot](../../challenges/tiers/before-refinement.scm) exactly. Ratios divide original work by generated work. One unit is one guest-machine transition or collection charge. Integer bit costs, compilation and elapsed time are excluded.

### Did it scale?

Each cell gives guest work at 32, 64 and 128 items. Both doublings on both streams must meet the [existing thresholds](../../TIERS.md#how-scoring-works). These are finite measurements. A growth pass still needs a saving on the shared input to count as a win.

| Program | Structured | Mixed |
| --- | ---: | ---: |
| prefix-repairs | 14,235,476 → 55,985,776 → 148,670,242 | 382,207 → 1,976,852 → 8,766,455 |
| merge-piles | 6,436,098 → 49,502,834 → 388,131,796 | 6,436,098 → 49,502,834 → 388,131,796 |
| burst-chain | 8,429,571 → 62,805,547 → 484,246,557 | 8,429,571 → 62,805,547 → 484,246,557 |
| palindrome-pieces | 986,283 → 3,889,179 → 15,444,062 | 651,501 → 2,561,092 → 10,142,061 |
| longest-palindrome | 287,942 → 1,113,907 → 4,379,311 | 572,838 → 2,278,157 → 9,137,899 |
| four-sum | 2,209,228 → 9,504,406 → 10,119,183 | 73,781 → 95,416 → 107,184 |

## What did the search contribute?

The emitter already knows how to index suffixes and cache calls. We reran the same emitter with different choices at the shared size and checked every result against the reference. The first column of costs keeps indexing and table threading with reuse disabled. The next caches all calls by all arguments. The last three use the discovered sites, varying only the address. Every lookup still checks the live arguments.

| Program | No reuse | All calls | Empty key | Full live key | Chosen key |
| --- | ---: | ---: | ---: | ---: | ---: |
| prefix-repairs | 880,753 | 595,407 | 3,775,290 | 595,127 | 595,127 |
| merge-piles | 295,236 | 110,232 | 1,268,951 | 86,116 | 86,116 |
| burst-chain | 222,555 | 125,231 | 991,946 | 96,627 | 92,485 |
| palindrome-pieces | 1,491,103 | 145,764 | 6,869,083 | 122,697 | 122,697 |
| longest-palindrome | 130,267 | 179,678 | 647,533 | 165,496 | 165,496 |
| four-sum | 307,545 | 352,068 | 1,375,501 | 351,760 | 351,760 |

Caching everything already saves work on merge-piles and palindrome-pieces. Choosing where to cache and dropping fixed fields brings burst-chain below its original cost. For that program the search further reduces the address from four fields to two. On the other five, using every varying live field costs exactly the same as the chosen key. Starting from an empty key and never refining it loses on every case.

| Procedure | Cached sites | Key positions | Checked positions | Answer conflicts | Alias conflicts |
| --- | --- | --- | --- | ---: | ---: |
| prefix-repairs / `drop` | `(2 6)` | `(0 1)` | `(0 1)` | 2 | 0 |
| merge-piles / `mass` | `(1 7)` | `(0 1)` | `(0 1)` | 3 | 0 |
| merge-piles / `drop` | `(3 8)` | `(0 1)` | `(0 1)` | 2 | 0 |
| merge-piles / `cost` | `(2 4)` | `(0 1)` | `(0 1)` | 3 | 0 |
| burst-chain / `at` | `(1 8)` | `(0 1)` | `(0 1)` | 2 | 0 |
| burst-chain / `drop` | `(5 9)` | `(0 1)` | `(0 1)` | 2 | 0 |
| burst-chain / `best` | `(4 6)` | `(0 1)` | `(0 1 2 3)` | 2 | 0 |
| palindrome-pieces / `drop` | `(2 6 7)` | `(0 1)` | `(0 1)` | 2 | 0 |
| palindrome-pieces / `pal` | `(1 8)` | `(0 1)` | `(0 1)` | 2 | 1 |
| palindrome-pieces / `pieces` | `(3)` | `(0)` | `(0)` | 1 | 0 |
| longest-palindrome / `at` | `(5 6)` | `(0 1)` | `(0 1)` | 2 | 0 |
| longest-palindrome / `pal` | `(1 7)` | `(0 1)` | `(0 1)` | 1 | 1 |
| four-sum / `has` | `(1 2)` | `(0 1 2)` | `(0 1 2)` | 3 | 0 |

Argument positions start at zero. Site numbers identify calls in the lowered equations. An answer conflict forces a distinction between two different results. An alias conflict separates two distinct live states that could keep evicting each other. Each decision has a [concrete trace](../../reports/refinement/verified.scm).

An [independent audit](../../refinement/audit.ss) reconstructed the probe rows for the six programs and the selector. It replayed all **31 conflicts** and enumerated all subsets at **45 decision points**, including each final key. Every proposal was a minimum for the constraints then known. All final keys separated the observed live states.

## The engine as its own input

The [original selector](../../lisp/derived/refine/choose.scm) branches on whether to include each feature. Two counterexamples forced its own key to retain both the remaining feature position and the outstanding obligations. Histories reaching that same pair can share a result. Bootstrapping took **917** selector work units. Compiling it again with its generated selector took **4,664** and produced identical output. We also checked both versions against exhaustive enumeration of 128 clause families over three features.

The [synthetic programs](../../refinement/examples.ss) carry several scores that advance in lockstep. The table sums every key-selection call made during discovery of each program. Cold cost includes bootstrapping once. All other compiler work, including tracing and code generation in host Scheme, is excluded.

| Features | Calls | Original | Generated | Generated cold | Original / cold |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 3 | 3 | 2,020 | 12,292 | 13,209 | 0.15× |
| 6 | 3 | 7,392 | 26,688 | 27,605 | 0.27× |
| 8 | 3 | 21,568 | 36,424 | 37,341 | 0.58× |
| 9 | 3 | 39,616 | 41,331 | 42,248 | 0.94× |
| 12 | 3 | 286,656 | 56,046 | 56,963 | 5.03× |
| 15 | 3 | 2,252,224 | 70,764 | 71,681 | 31.42× |

With a hard limit of **100,000** guest selector units, the original stopped during the 15-feature search. The generated selector completed it in **71,681** including bootstrap. An uncapped run confirmed the same decisions and code. A separate single 12-feature call with singleton obligations at positions 0 and 11 went from 551,860 to 17,659 units.

**The benchmark searches are small.** Replaying all 14 with each selector produced identical decisions, evidence and code after renaming temporary variables. The 29 calls used at most 4 features and cost 15,511 units with the original, 79,949 with the generated selector before bootstrap. The default uses the original through seven features, including every call here. Self-application added zero benchmark wins. The crossover depends on the clauses.

## A counterexample to trusting the probes

In a [control program](../../refinement/examples.ss), two scores agree on every probe. Only an input containing 99 can separate them. Removing the extra equality check in a deliberately broken version produced **79** on `(0 0 0 99)`. The source, independent evaluator and guarded version all returned **72**. The checker also exercised arithmetic address collisions and a provably unused history field. In all, 747 extra source, reference and generated comparisons passed. Mutating the saved evidence or code caused rejection for every accepted program.

Run `make refinement-test` for the isolated search, [controls](../../refinement/check.ss) and [self-application](../../refinement/self.ss). Run `make tiers-test` for fresh growth sweeps and a byte-for-byte comparison of the full scorecard.
