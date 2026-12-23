# Kiln Horizon on blue0

The [active list](../prompts/blue0.md) covers C01 through C128. Implementations
stay in `datastructures`. Tests, examples and maintained measurement drivers
are native Mojo. The [reference appendix](references.md) describes separate
Boost comparisons. Input equivalence, correctness and timing are separate
checks. See the [verification scope and integration notes](#verification-scope-and-integration)
for the final package results and outstanding platform checks.

## Preliminary audit

The baseline is `580f080`. Its expansion commit added plans only. All eight
earlier CPU algorithms remain present, including checked integer fields,
Horspool search, streaming statistics, rank selection and integer sorting.
The older KMP implementation is also available. No A-series codec, sparse
matrix or ODE solver was found in the source inventory. In particular `SparseTable` is a range-query
structure and `CSRGraph` stores graph adjacency. Neither canonicalizes
numeric triples for C49. B-series graph and spatial assignments and their
drivers are absent from this branch.

The baseline has 63 test tasks. Sixty use TestSuite with 392 reported
cases, alongside B-tree validation, the owned B-tree trace (24,000
operations) and 2,448 BallTree query bundles. The additional audit uses
the following deterministic native probes.

* **Wire fields.** For signed and unsigned 2, 3, 4 and 8 byte fields in
  each byte order, start at 1, 3 or 11 after a nonempty prefix. Cut the
  span at every length from the start to one byte before the complete
  field. All 204 cuts rejected both reads and writes with
  `EndianError.out_of_bounds`. The entire buffer including prefix and
  suffix survived. At exact fit, a store preserved both guards. This is
  field-level atomicity. A multi-field transaction needs its own contract.
* **Moments.** For each of 1.5, 1.5 × 2³⁰, 1.5 × 2⁻³⁰, −1.5 and ±10¹²
  use the adjacent representable numbers low and high, equidistant by
  one local gap g. Repeat [low, high, center] 1 through 65 times and
  compare with center and population variance 2g²/3. Widths 1, 2, 4
  and 8 cover 1,560 results. Maximum absolute mean error was zero and
  maximum relative variance error was 3.34 × 10⁻¹⁶ rounded up. Starting
  with [3, 5], replace each of 67 twos in turn with NaN, either infinity
  or 10²⁰⁰. All 1,072 rejected batches preserved the count, mean and
  both variances. See [the error model](statistics.md#checks-and-numerical-limits).
* **Timing boundaries.** Review all eleven executable drivers and their
  shared timer. Generate sizes, distributions, offsets and queries before
  starting each timer. Restore mutated inputs outside timed batches except
  for deliberate pairs of byte reversals. Keep construction in the
  one-shot Horspool and bitset construction cases. Check both equal-range
  endpoints, all bitset words and counts, guarded stores and loads,
  complete sorted outputs, record permutations, partition inequalities
  and the mean and variance before timing. The scan, set and Horspool
  drivers already check results before sampling. The statistics driver
  can use translated sums and squared sums here because these bounded
  dyadic fixtures have exactly representable sums. The same calculation
  can lose accuracy on other data.

Both clean baseline suites passed, including the three custom runners,
endian and statistics examples and their packaged consumers. With the
preflight changes, the eleven drivers ran 1,495 workload and variant
combinations on each CPU. The 10,465 recorded rows per host after two
warmups per combination agreed in dimensions, iteration counts and
checksums. These runs verified the drivers. Their elapsed times include
uncontrolled load and tracing on AMD and support no comparison of CPUs.

## Verification method

Use Pixi 0.85.0 with the unchanged lockfile
`0ae459070d51a45477a99c4139bfee34b8b9108f7417c0814664321f84b04aa0`
(SHA-256) and Mojo 1.3.0 (421b1046). Build independent clean archives of
the staged Git tree with installed dependencies on Intel Core Ultra 7 255H
and AMD Ryzen Threadripper PRO 9955WX, Linux x86-64. Compare sorted SHA-256
manifests of all build inputs under the C locale. Omit ignored directories
and prior binaries. Inspect imports, helper paths, build options and
`readelf -d` dependencies. Use the shared Intel lock throughout each build,
test run or timing comparison. Only these two platforms are covered.

If the shared CPU lock is busy, keep the exact candidate and
record Intel verification as pending. An AMD-only measurement
describes blue0 alone. Each full run below identifies its host.
An Intel component check and a full wave check are recorded
separately in the local ledger.

For a component named `range_operations` run the following commands
from the clean project root. Repeat with the corresponding file stem and
hyphenated task names. Run the full test task at the end of each wave.
Disable toolchain telemetry. On Intel run inside a disconnected network
namespace. On the AMD test machine enforce offline operation by denying
socket creation to the command and its descendants with
`strace -f -e inject=socket:error=ENETUNREACH`. Use a separate untraced
execution when collecting comparative timings.

```sh
export PIXI_OFFLINE=true MODULAR_TELEMETRY_ENABLED=false
pixi run --offline --locked build
pixi run --offline --locked test-range-operations
pixi run --offline --locked example-range-operations >build/example.out
pixi run --offline --locked mojo build -O3 --fp-mode contract=off \
  -I build examples/range_operations.mojo -o build/client
build/client >build/consumer.out
cmp build/example.out build/consumer.out
readelf -d build/client
pixi run --offline --locked test
```

Compile each maintained driver with the same `mojo build` flags as the
consumer, replacing the source path and destination. Use CPU 3 for single
thread runs and CPUs 0–3 for the explicit worker experiment. Keep timings
under the [benchmark protocol](algorithm-benchmarks.md#protocol). Timing
checksums only show that results were consumed. Inspect full output or
validate the whole certificate separately before measuring.

## Wave 4 integration and reassessment

The bounded reader pilot uses the C16 package, `-O3 --fp-mode contract=off`
and CPU 3 on each host. Each record contains a little-endian UInt32
index and three big-endian UInt16-length-prefixed fields. Use the 16
bytes of UUID `00112233-4455-6677-8899-aabbccddeeff`, ASCII `TeMp` and
`-12.50e+1`. Check the tag case-insensitively and require full decimal
consumption. Commit only after decoding all three fields. Validate each
result against (index, version 6, bits of −125). Reject all 39 partial
lengths at the second record and corruptions at offsets 5, 24, 30 and
38, then retry from the unchanged cursor. Repeat the one-byte-short
failure and successful retry at every record.

The caller supplies 39n bytes plus a separate corruption fixture of
the same size. Setup stages each 39-byte record and copies it into
the destination. On the read path the spans borrow the payload, the
UUID copies 16 bytes inline and the three scalar results require no
caller heap storage. There is no per-read heap allocation in these
source paths. These are byte and ownership counts from the code,
excluding allocator overhead, cache traffic and compiler temporaries.
The failed final field check also reads the first two fields. Time a
whole batch, folding all three results into a checked sum. Two warmups
and seven observations give median ns per accepted row (MAD).

| Records | Intel clean | Intel retry | AMD clean | AMD retry |
|---:|---:|---:|---:|---:|
| 64 | 52 (1.1) | 75.6 (1.5) | 20.7 (0.31) | 30.7 (0.16) |
| 4,096 | 51.4 (0.14) | 73.4 (0.26) | 18.9 (0.007) | 29 (0.015) |
| 65,536 | 18.4 (0.31) | 26.4 (0.23) | 18.9 (0.011) | 29 (0.056) |

Retry cost 1.43–1.53 times the clean run within the same batch. The
sharp Intel change at the largest size needs a frequency-controlled
rerun before interpreting size effects. These fixtures demonstrate
composition and recovery. No field usage telemetry is available.
The cache and network pilots belong to the separate D track.

Continue with structured data under the approved full queue. Reuse
the tested decimal and record boundaries. Keep scalar defaults where
hardware or size reverses the ranking. The main risks carried forward
are cost on extreme decimal inputs, UUID output cost, nesting and
allocation limits, and conditioning in the numerical waves. Include
strict error-bound and resource checks before any numerical speedup.

## Wave 8 integration and reassessment

An external Mojo consumer of the C32 package runs record extraction
without comparison code. For each zero-based i generate one compact
UTF-8 object with these fields in order.

- `meta` contains `a/b` set to literal π and `date` set to 2024-02-28
  or 2024-02-29 by parity.
- `url` contains `https://[::1]/a%2Fb//?tag=%2B\u0026flag&empty=#`
  with a literal JSON escape before `flag`.
- `v` contains the decimal integer i followed by `.25`.

Reset a depth-eight validator per record. Feed chunks, finish and
build the document from the same bytes. Resolve the name with
`/meta/a~1b`, parse the date, check the three path segments, decode
the first to `a/b`, verify the empty fragment, decode the tag to
`+` and distinguish a missing value from an empty one. Check each
reading and day before timing. Use the paired median/MAD operation
on all readings, expecting n/2−0.25 and n/4. Include validation,
materialization, lookups, decoding and aggregation. Consume both
statistics and the sum of days.

For i=7, verify all 107 two-chunk splits including empty chunks.
Reject each of 106 proper prefixes. Repeat every split with day 30,
invalid percent hex, an unescaped slash, an explicit value on
`flag`, a bare decimal point after 7 or a lone high surrogate.
Retry a valid record with the same validator after each rejection.
Both hosts passed.

At n=16, 256 and 4,096 the caller holds 1,702, 27,538 and 445,354
payload bytes in n strings, plus headers and capacity slack. Allocate
one n-element reading vector and one n-element working copy for the
statistics. The validator stack is bounded. The per-record tree,
copied strings and decoded fields add O(longest record) live bytes.
The tree repeats the parse even when the caller wants four fields.

The nine batches per host use chunks of 1, 31 and 4,096 bytes, two
warmups and seven timed passes. At n=4,096 median ns per record (MAD)
were as follows under the [verification method](#verification-method).

| Host | Byte | 31 bytes | Whole record |
|---|---:|---:|---:|
| Intel | 2,090 (2.4) | 1,563 (6.3) | 3,337 (4.8) |
| AMD | 2,068 (0.85) | 1,551 (0.69) | 1,527 (0.38) |

Intel's whole-record median at 256 was 1,527 (11). The shift between
batches limits conclusions about chunk size. Continue to C61–C62
with the owned path as a check for selective extraction. Preserve
strict validation of skipped values. For waves 9–12, prioritize
tail accuracy, conditioning, resource limits and counterexamples.
The network replay pilot remains on the independent D track.

## Wave 12 numerical review

The first wave 12 revision passed 559 suite cases and the three
manual runners per host. A separate package consumer then combined
C33, C38, C42 and C48. At 64, 128, 256 and 512 equal intervals
on [−4,4], sample the standard normal CDF and its analytic density
exp(−x²/2)/√(2π). Build a cubic Hermite curve. On each interval
also solve for power coefficients in the normalized coordinate
using the endpoint values and the two slopes multiplied by the
width. Reuse one LU factorization of the four constraints at 0 and
1. Compare both midpoint values to the CDF and integrate the
curve's derivative with the two-node Gauss rule. Both hosts agreed.

| Intervals | Max midpoint error | Max difference of cubic values | Max integral error vs knot increment |
|---:|---:|---:|---:|
| 64 | 3.48×10⁻⁷ | 1.12×10⁻¹⁶ | 6.94×10⁻¹⁸ |
| 128 | 2.19×10⁻⁸ | 1.12×10⁻¹⁶ | 3.47×10⁻¹⁸ |
| 256 | 1.37×10⁻⁹ | 1.12×10⁻¹⁶ | 1.74×10⁻¹⁸ |
| 512 | 8.55×10⁻¹¹ | 1.12×10⁻¹⁶ | 8.68×10⁻¹⁹ |

Upper bounds are rounded up. This is a well-scaled consistency
check on 960 intervals. It does not characterize tail-relative
accuracy or ill-conditioned systems.

Two stress cases changed the adaptive quadrature API.

* Integrate the indicator of (1/4,1/4+2⁻²⁰) over [0,1].
  All 74 samples missed it at the stopping test. Splitting at
  the two boundaries gave 9.53674316318×10⁻⁷ in 87 calls, close
  to the exact 2⁻²⁰. With absolute tolerance 10⁻¹⁸ and relative
  tolerance zero the ordinary split integral reported an unresolved
  tail after 1,403 calls. Supplying the distances from the endpoints
  recovered the exact value in 193 calls.
* Integrate exp(−x/s)/s for x>0 and s=10⁻²⁰⁰. The default scale
  gave only zeros in 97 calls. Setting the distance scale to s
  yielded 1 in 762 calls.

Both probes originally appeared to converge to zero. The revised
[C43 and C44 stopping rule](quadrature.md#all-zero-samples-on-a-nonempty-domain)
reports `sampled_zero`. This still cannot detect a missed peak
when other features produce nonzero samples. The native regression
adds one case. Repeating the full wave and the integration checks
produced the table below. General cancellation, sensitivity to
conditioning, finite sample budgets and the limited domain of the
Boost comparisons remain relevant to the next solver work.

## Wave 32 integration checks

Build two separate Mojo programs on Intel against the C128 package.
Use `-O3 --fp-mode contract=off -I build`, pin to CPU 3, then repeat
with `--sanitize address`. Compare the output streams. Both programs
use only the public package and the standard library.

### Signals, masks and snapshots

For each width w in 3, 15, 16, 17, 63, 64, 65 and height h
in 1, 7, 23, use row padding 0, 5 and 257. Use three guard bytes
before and after the padded buffer, fill all guard and padding
bytes with 255 and reverse row order on odd frames. For frame
t=0…6 and row y take a foreground length of (3y+2t) mod (w+1),
except use zero when y+t is divisible by four. Always use one
for row zero. Set the sample to 203 when (x+5y+t) mod w is
below this length and 4 otherwise.

Require the Otsu cut to be 4. Compare scalar and width-16 masks,
check the original bytes with guards, then clear the source.
A pixel in the 3×3 dilation is active exactly when its squared
distance to the foreground is at most two. Compare these masks
and recover row counts from a summed-area table, direct counting
and grouped reduction of distance-zero pixels. Use batch sizes and change
limits 1, 5, 64 and 1,024. Replay changes in the nonempty
rows, checking the key order, old values and complete new counts.

Apply FIR taps [1,−1] to each updated count vector, splitting
at t mod (h+1) with zero history. Compare the direct differences.
Use them as the right-hand side of a symmetric tridiagonal system
with diagonal 4 and off-diagonals −1. Compare Jacobi-scaled
conjugate gradient (relative tolerance 10⁻¹³ and cap 2h) with
direct elimination. Strict diagonal dominance gives an inverse
infinity norm at most 1/2. With entries bounded by 65 and at most
23 rows the right-hand side has Euclidean norm at most 65√23.
The stopping rule then bounds the largest absolute solution
error by 65√23 × 10⁻¹³/2 < 1.6×10⁻¹¹ in exact arithmetic.
Allow 10⁻¹⁰ including rounding.

Both runs agreed on 1,512 transitions with 3,588 inserts,
3,816 removals and 6,216 updates. The largest absolute difference
between the two solvers was below 2.23×10⁻¹².

### All four batch operations

Use n=0, 1, 13, 257, 4,097 and 65,539. Split serials 0…n−1
into consecutive runs of at most B records, for B=2, 7, 64.
Give the sort a budget of B slots. Start with an empty mapping
and visit phases p=0, 0, 1, 2. Let g=⌊n/7⌋+1. Assign serial i
the key (37i+⌊i/9⌋+7p) mod (g+2) minus one and quantity
1+((11i+p) mod 29). Check stable key order and input preservation.
For each k in [0,g) with k mod 7 different from p, join all
its records to the rates 1…m where m=1+(k mod 4).

Aggregate the products of quantity and rate by key. Pause before
accepting more than L products or after a poll budget of
11+(prior pauses mod 13). Feed each accumulated batch, including
empty batches. Use L=1, 31, 513 for both the receiver capacity
and the subsequent differ's key limit. Independently build a
dictionary from unsorted input by multiplying the quantity by
m(m+1)/2 for each matched key. Check every group, the total pair
count and a replay peak of at most four right records. Apply
changes to the previous snapshot, checking both values and the
full mapping. Repeating phase zero must emit no events.

Both runs agreed across 216 transitions. The join delivered
5,390,496 pairs and resumed after 2,106,861 pauses. Applying
all 255,735 changes reproduced the expected snapshots.

## Verification scope and integration

C01–C128 have native implementations, default tests, runnable
examples and measurement coverage. Keep the single
`datastructures` package and its existing imports. When combining
the branches, preserve both sets of exports in
`src/datastructures/__init__.mojo`, both sets of Pixi tasks and
both dependency lists for `test` and `example`. Combine the
[source inventory](kiln.md#source-inventory-on-mojo-130) and
[reference procedures](references.md) as well. The Mojo pin and
Pixi lockfile are unchanged.

All 32 full suites passed on Intel. The first 27 passed on AMD
through C108. The assigned host remained inaccessible after the
reimage. C109–C128 still need AMD component tests, examples,
package builds and consumers, measurements, comparisons and
five full suites.
Additional comparisons for C66–C68, C71, C73, C80–C81, C83,
C85–C86, C96, C102 and C106–C108 also need AMD runs. Their
original native checks passed on both hosts. ARM64 Linux and
Apple Silicon remain unverified.

### Final package checks on Intel

Use the C128 build inputs for these checks. All 350 Mojo files,
the manifest and the lock matched the clean archive. The only
imports were from the Mojo standard library and local modules.
Under the [verification protocol](#verification-method), the
clients, drivers and native fixture programs listed only the
Mojo compiler runtime, libc and libm as direct shared libraries.
The instrumented tests additionally listed libasan.

* Run `pixi run --offline --locked example`. Copy only the 95
  examples and `build/datastructures.mojoc` to a separate directory.
  Rebuild each with `mojo build -O3 -I build` and the task's
  floating-point mode. All 95 clients reproduced the nonempty
  output lines of the source examples.
* Repeat with only the tests and package. Add `--sanitize address`,
  preserving the two explicit `-O0` settings. All 97 runners
  passed again. The 778 case names matched within their 94
  suites. All three custom runners reproduced their results.
  Another 17 programs failed compilation with the intended
  diagnostics for invalid borrows, aliasing, types and widths.
* Recompile a native consumer for each of the 128 comparison
  fixtures. Use the revised C35 and C44 fixtures. The package
  reproduced all 20,017,079 lines of saved native results byte
  for byte. The supplemental large-histogram trace matched
  separately. Run the [grid and star](iterative-solvers.md#larger-systems-with-known-answers),
  [signal](signals.md#streaming-checks-across-all-four-operations),
  [image](image-analysis.md#transformed-rasters-and-masks)
  and [batch](#wave-32-integration-checks) checks in optimized
  and AddressSanitizer builds. Their outputs matched.
* Rebuild all 45 maintained drivers. The 6,248 workload and
  variant combinations, with seven samples each, reproduced
  their iteration counts and checksums. Compare the 43,736
  rows excluding elapsed times. The published timing tables
  retain the original measurements.

Across the 108 IDs with both hosts, all native workload checksums
matched. The 93 IDs with comparison outputs on both hosts had
byte-identical native traces. The separate Boost builds produced
identical traces for 91 of those IDs.

### Limits of the comparisons

Some traces cover only part of an operation. A reference that
loads all records into memory cannot verify how many rows a
stream retains, when it reads or how it recovers from failure.
Scalar and SIMD timings apply only to the hosts and fixtures
in each chapter. Keep the scalar defaults where sizes or
processors disagree.

* The [binomial](distributions.md#c34--bounded-binomial-counts) and
  [Poisson](distributions.md#measurements-and-comparison-gaps) traces
  differed slightly between the two Boost builds. Both comparisons
  met the stated rules. The external Poisson check uses separate
  quadrature where the direct distribution failed or lost accuracy.
* For [semi-infinite integration](quadrature.md#c44--semi-infinite-integration),
  67 of 3,072 pairs on each host exceeded the fixed comparison
  threshold at a requested tolerance of 10⁻⁶. Both methods met
  that tolerance. An isolated peak can still escape sampling.
  Check the stopping status and choose intervals or scales
  that resolve known features.
* In [omission estimates](resampling.md#c100--leave-one-out-mean-and-variance),
  97 shifted means differed by one binary64 step, exceeding
  the original absolute error target. All 97 were exact ties.
  Neither method always chose the even neighbor.
  For [scaled norms](numerical-stability.md#c103--scaled-vector-norms),
  direct L2 evaluation underflowed in 1,028 reference results per
  CPU. The independently rescaled comparison passed.
* The [least-squares comparison](linear-systems.md#c107--least-squares-with-reusable-qr)
  covers one predictor with intercept. A25 is absent here.
  General QR and rank checks rely on native tests.
* [Power iteration](iterative-solvers.md#c112--power-iteration)
  can certify a small residual without establishing dominance.
  Check the evidence and solver status before using an estimate.
* [Otsu masks](image-analysis.md#comparison-and-rounding-differences)
  differed in 2,130 of 12,276 cases with Boost.GIL's truncated
  class means. Keep the exact criterion. An independent integer
  comparison agreed on 2,258 large histograms. All 65,536 fixed
  byte and cut pairs agreed with GIL.

## Components

| Wave | IDs | Invariants, costs and verification |
|---|---|---|
| 1 | C01–C04 | [Range operations](range-operations.md) |
| 2 | C05–C08 | [Sorted and grouped data](sorted-operations.md) |
| 3 | C09–C12 | [Text transformations](text-operations.md) |
| 4 | C13–C16 | [Number codecs](decimal.md) and [binary records and UUIDs](records.md) |
| 5 | C17–C20 | [Structured data](json.md) |
| 6 | C21–C24 | [URI components](url.md) |
| 7 | C25–C28 | [Calendar arithmetic](calendar.md) |
| 8 | C29–C32 | [Sample statistics](sample-statistics.md) |
| 9 | C33–C36 | [Probability distributions](distributions.md) |
| 10 | C37–C40 | [Checked interpolation](interpolation.md) |
| 11 | C41–C44 | [Numerical integration](quadrature.md) |
| 12 | C45–C48 | [Dense matrix operations](dense-matrix.md) |
| 13 | C49–C52 | [Sparse and structured matrices](sparse-matrix.md) |
| 14 | C53–C56 | [Time stepping](time-stepping.md) |
| 15 | C57–C60 | [Streaming algorithms](streaming.md) |
| 16 | C61–C64 | [End-to-end workloads](workloads.md) |
| 17 | C65–C68 | [Sequence dynamic programming](sequences.md) |
| 18 | C69–C72 | [Scheduling and planning](planning.md) |
| 19 | C73–C76 | [Sequence partitions and paths](partitions.md) |
| 20 | C77–C80 | [Streaming text](stream-text.md) |
| 21 | C81–C84 | [Search and replace](search-replace.md) |
| 22 | C85–C88 | [Record formats](record-formats.md) |
| 23 | C89–C92 | [Ordering and selection](ordering.md) |
| 24 | C93–C96 | [Rolling analytics](rolling.md) |
| 25 | C97–C100 | [Statistical resampling](resampling.md) |
| 26 | C101–C104 | [Numerical stability](numerical-stability.md) |
| 27 | C105–C108 | [Direct linear systems](linear-systems.md) |
| 28 | C109–C112 | [Iterative solvers](iterative-solvers.md) |
| 29 | C113–C116 | [Signal processing](signals.md) |
| 30 | C117–C120 | [Raster operations](raster.md) |
| 31 | C121–C124 | [Image analysis](image-analysis.md) |
| 32 | C125–C128 | [Batch processing](batch-processing.md) |

### Full native checks

Wave 9 passed 509 cases initially and 510 after adding the
[subnormal tail regression](distributions.md#final-rounding-of-distant-poisson-tails).
Wave 12 passed 559 initially and 560 after adding the
[missed peak regression](quadrature.md#all-zero-samples-on-a-nonempty-domain).

Counts cover the full suite, excluding separate component invocations.
AMD wave 27 dispatched all 91 dependencies of the test task in the
same clean offline archive, up to 12 at once. The BallTree dependency
expands to two runners. The other waves used the full command.
Every run includes the three custom runners from the audit.
No TestSuite cases failed or were skipped. Intel catch-up runs
use the saved source trees for the corresponding wave. After
the AMD reimage, “Access” means that a verified login and
allocation check are still required for that run. Timing tables
with Intel results alone make no claim for the other CPU.

| Wave | Intel tasks | Intel suites / cases | AMD tasks | AMD suites / cases |
|---|---:|---:|---:|---:|
| 1 | 64 | 61 / 403 | 64 | 61 / 403 |
| 2 | 65 | 62 / 414 | 65 | 62 / 414 |
| 3 | 66 | 63 / 426 | 66 | 63 / 426 |
| 4 | 68 | 65 / 443 | 68 | 65 / 443 |
| 5 | 69 | 66 / 457 | 69 | 66 / 457 |
| 6 | 70 | 67 / 468 | 70 | 67 / 468 |
| 7 | 71 | 68 / 478 | 71 | 68 / 478 |
| 8 | 72 | 69 / 491 | 72 | 69 / 491 |
| 9 | 73 | 70 / 510 | 73 | 70 / 510 |
| 10 | 74 | 71 / 526 | 74 | 71 / 526 |
| 11 | 75 | 72 / 542 | 75 | 72 / 542 |
| 12 | 76 | 73 / 560 | 76 | 73 / 560 |
| 13 | 77 | 74 / 574 | 77 | 74 / 574 |
| 14 | 78 | 75 / 594 | 78 | 75 / 594 |
| 15 | 79 | 76 / 609 | 79 | 76 / 609 |
| 16 | 81 | 78 / 626 | 81 | 78 / 626 |
| 17 | 82 | 79 / 634 | 82 | 79 / 634 |
| 18 | 83 | 80 / 642 | 83 | 80 / 642 |
| 19 | 84 | 81 / 650 | 84 | 81 / 650 |
| 20 | 85 | 82 / 659 | 85 | 82 / 659 |
| 21 | 86 | 83 / 667 | 86 | 83 / 667 |
| 22 | 87 | 84 / 675 | 87 | 84 / 675 |
| 23 | 88 | 85 / 684 | 88 | 85 / 684 |
| 24 | 89 | 86 / 692 | 89 | 86 / 692 |
| 25 | 90 | 87 / 700 | 90 | 87 / 700 |
| 26 | 91 | 88 / 708 | 91 | 88 / 708 |
| 27 | 92 | 89 / 716 | 92 | 89 / 716 |
| 28 | 93 | 90 / 733 | Pending | Access |
| 29 | 94 | 91 / 744 | Pending | Access |
| 30 | 95 | 92 / 753 | Pending | Access |
| 31 | 96 | 93 / 765 | Pending | Access |
| 32 | 97 | 94 / 778 | Pending | Access |
