# Kiln Horizon on blue0

The [active list](../prompts/blue0.md) covers C01 through C128. Implementations
stay in `datastructures`. Tests, examples and maintained measurement drivers
are native Mojo. The [reference appendix](references.md) describes separate
Boost comparisons. Input equivalence, correctness and timing are separate
checks.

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
