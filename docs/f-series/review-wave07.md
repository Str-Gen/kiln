# F025–F028 · Checked values and packed masks

[Exact arithmetic](../checked-values.md) shares a compile-time widening
rule. A 64-bit multiplication can use a 128-bit intermediate without
allocating any storage for arbitrary precision. All signed fraction
types use the common unsigned [binary gcd](../e-series/integer-factors.md).
[TriBoolColumn and BlockedBloomFilter](../packed-masks.md) share
DynamicBitSet storage, bulk word operations and the same lane-to-bit
mapping used for ordered batch faults.

## Comparisons

Follow the [checked-value and mask protocol](../references.md#checked-values-and-packed-mask-panels).
All counts below are from the Intel launch machine.

| Panel | Raw rows | Result |
|---|---:|---|
| F025 | 65,539 | Both reduced inputs, four operations and ordering matched Boost.Rational and independently reduced integer products |
| F026 | 180,950 | Of 904,750 status/value pairs, 904,746 matched Boost.SafeNumerics. Every pair matched an unbounded integer model |
| F027 | 65,539 | All seven states matched Boost.Logic. Every packed width reproduced all five result columns |
| F028 | 134,499 | 126 headers, 19,818 words and 114,555 queries matched Boost.Bloom |

For **F026** each signed type has one difference. With both arguments
equal to the signed minimum, Boost returns that minimum as a successful
remainder. Kiln returns zero. The first four operations and all statuses
must agree even on these rows. The comparison rejects any other
difference. Native tests cover all 917,504 byte combinations of sign,
operand pair and operation, with and without a mask. They also check
the first failing index with conflicting categories, both division
rules against the stdlib, and checked multiplication against `try_cast`.

### Additional range and layout checks

- For each signed width, form the Cartesian fourth power of
  [min, min+1, min/2, −2, −1, 0, 1, 2, max/2, max−1, max] with
  truncating division. Append 65,539 groups of four successive words
  of the [reference sequence](../references.md#checked-values-and-packed-mask-panels)
  from seed 968701, cast to that width. For i mod 7 from 1 to 5,
  respectively set b=1, d=b, (c,d)=(b,a), c=a or b=2^(s mod width)
  in the original bit width, with s the fourth word. Check each
  constructor in order, then ordering and all four operations when
  both succeed. Compare against exact cross products and signed
  reduction before checking limits. All **320,720** input groups
  passed, including 920,858 overflow outcomes and 14,269 zero errors.
- The E001 gcd and LCM replay matched the recorded Boost.Integer digest
  over 9,458 rows. The new Euclidean model checks 12,000 additional
  pairs in both operand orders.
- For F028 also compare scalar and grouped routing without allocating
  large tables. Use k=9, block counts 1, 2, 7, 65536, 2³²−2, 2³²−1,
  2³², 2³²+1 and floor(Int.max/64). For each width 2, 4, 8, 16 start
  at `0xfaf96c8aa32da228`. Draw 4,096 full groups per count and use
  the final word of each group as seed. All **1,105,920** positions
  and masks matched, including the switch to 128-bit routing.
- At a request of 65,537 bits, actual capacity 65,600 and 4,099
  inserted rows, the set held 3,514 distinct keys. Of 4,226 queries
  2,360 were present and all passed. For the other 1,866, one, four
  and nine probes yielded 81, 7 and 5 false positives respectively.
  The figures apply to these specific repeated keys and seeds.

### SHA-256 of raw rows

| Panel | Digest |
|---|---|
| F025 both | `d12c3bd0fd27b55f639c6ea08304c9bb3b39979a2d7cdeeb6928e0466b3cb571` |
| F026 Kiln | `3e2827834d524072caf754a10394331773bb0dc9baa9e16506c55f3504967406` |
| F026 Boost | `3f9c3f352ce10f10a87a2ddf254c3b9ebc1a035bc0927356bbd1a7876c094ee7` |
| F027 both | `8ff0cf8fcfa7f5bf887fbcda96fd664c0e40cf7be85bd5ceb5e2d7c1817e5c3e` |
| F028 both | `24c51432d73721da6e7e302e289b50f138d7841f194e7a6a3db5245680866f07` |

## Measurement protocol

Intel Core Ultra 7 255H, AVX2, P core at logical CPU 3, powersave,
Mojo 1.3.0 (421b1046), G++ 16.2.1, [pinned headers and compiler flags](../references.md#checked-values-and-packed-mask-panels).
Keep raw CSVs under `profiling/F025/intel/` through `profiling/F028/intel/`.
Run each executable alone under `taskset -c 3`. Use an extra native
warmup process and then three rounds, rotating native, Boost and
previous native versions where available. Frequency changes can
affect between-process comparisons. Within a process discard two
samples and retain seven. Rotate the first width on each sample.
Prepare n = 7, 257, 4,099 and 65,539 elements outside timing.
Use max(2, floor(16384/n)) repetitions per sample, consuming results
and checking the sum modulo 2⁶⁴. Use exact arithmetic independent
of both implementations to check every timing row. Also check the
sample grid and require positive finite durations.

- [Rational](../../benchmarks/rational.mojo) uses the F025 inputs.
  Normalize Int64 pairs or add and multiply prebuilt fractions,
  accumulating numerator + 128 × denominator. Compare prebuilt
  Int64 or Int32 pairs into n newly allocated signed bytes and sum
  the signs plus one. The earlier implementation uses Euclidean
  remainders and divides in the doubled type for all cancellations.
- [Checked integers](../../benchmarks/checked_integer.mojo) draws
  Int32 pairs from seed 437. Subtract 16384 from bits 0–14 for a,
  add one to bits 32–41 for b. Allocate a length-n output for addition,
  multiplication, truncating division and two more additions. Masked
  addition skips i mod 7 = 2 with left operand Int32.max. The final
  addition sets just the last left operand to Int32.max. Sum the
  output or consume the first failing index. Boost uses the same
  skip rule, first failure and allocation.
- [Three-valued logic](../../benchmarks/tribool.mojo) uses F027 inputs.
  Measure packing the first input separately, then AND, OR, equality
  and negation on prebuilt inputs. Include allocation and the sum of
  the numerical state codes. Two packed planes cost 16 ceil(n/64)
  payload bytes per column. Boost and scalar Mojo materialize n
  states. The earlier packer applies two checked bit writes per row.
- [Blocked Bloom](../../benchmarks/blocked_bloom.mojo) uses F028 seeds,
  repeated keys and probe counts, requesting 16n+1 bits. Construction
  includes zeroing, inserting once and counting set bits. On a
  prebuilt filter query the n original keys, n keys from seed+7 and
  n from seed+7 with odd indices replaced by original keys. All
  implementations allocate ceil(n/64) result words, set candidate
  bits in order and consume the population. Compare both single calls
  and range insertion / callback queries in Boost. The earlier native
  layout routes and mixes all groups using 128-bit products.
- The [E001 driver](../../benchmarks/integer_factors.mojo) checks the
  earlier Euclidean helper and the shared binary helper under the
  [original distributions and repetition counts](../e-series/integer-factors.md#reference-procedure-and-status).
  Alternate which runs first across three rounds. Keep the two
  stdlib variants on small magnitudes in both binaries.

## Intel measurements

All 21,084 checked-value and mask samples and 630 factor samples
passed the checksum tests. The tables give ns per input row at
n = 65,539. Each entry is the median of three process medians
(seven observations each). For list results these times
include allocating, storing and consuming the output. The workload
fits the last-level cache. Use the paired measurements below to
assess implementation changes. Elapsed time varied considerably across
processes, including a factor of more than two with identical code.
Treat separate Boost and native times as observations on this host.

| Workload | Width 1 | 4 | 8 | 16 | Boost scalar |
|---|---:|---:|---:|---:|---:|
| Compare Int64 fractions | 1.030 | 1.156 | 1.176 | 1.163 | 27.013 |
| Compare Int32 fractions | 0.627 | 0.896 | 0.870 | 0.915 | 23.806 |
| Checked add | 0.508 | 0.366 | 0.339 | 0.331 | 0.359 |
| Checked multiply | 0.441 | 0.487 | 0.389 | 0.396 | 0.224 |
| Truncating quotient | 1.458 | 0.545 | 0.497 | 0.535 | 1.269 |
| Masked add | 0.734 | 0.536 | 0.513 | 0.536 | 0.430 |
| Final add fails | 0.289 | 0.167 | 0.133 | 0.134 | 0.321 |

At width eight the per-process ratio of scalar to grouped quotient
time was 2.93–2.94. For a final overflow it was 2.17–2.18.
Widened fraction comparisons adjust the sign exactly even at the
signed minimum. In these batches scalar comparisons were quicker
than every explicit wider group. Width one stays the default.

| Logical operation | Unpacked | 1 word | 4 words | 8 words | Boost unpacked |
|---|---:|---:|---:|---:|---:|
| AND | 0.873 | 0.025 | 0.013 | 0.013 | 5.449 |
| OR | 0.888 | 0.025 | 0.013 | 0.012 | 5.117 |
| Equal | 0.860 | 0.025 | 0.013 | 0.012 | 6.804 |
| NOT | 0.669 | 0.013 | 0.006 | 0.006 | 2.858 |

Packing one plane pair and counting states took 0.112 ns per
input row in this panel. The unpacked and packed results convey the
same states with different storage. The timings above assume the
inputs are ready in their respective formats.

| Bloom workload | Width 1 | 4 | 8 | 16 | Boost scalar | Boost range |
|---|---:|---:|---:|---:|---:|---:|
| Build, p=1 | 2.536 | 3.173 | 2.779 | 2.680 | 2.249 | 2.342 |
| Build, p=4 | 3.339 | 3.596 | 3.273 | 3.270 | 3.061 | 3.071 |
| Inserted, p=4 | 3.636 | 2.730 | 2.778 | 2.653 | 3.891 | 4.165 |
| Second seed, p=4 | 3.175 | 2.743 | 2.794 | 2.648 | 3.887 | 4.154 |
| Mixed, p=4 | 3.415 | 2.740 | 2.779 | 2.646 | 3.932 | 4.168 |
| Build, p=9 | 3.679 | 4.230 | 3.999 | 3.791 | 5.083 | 4.577 |
| Second seed, p=9 | 3.778 | 3.496 | 3.520 | 3.280 | 4.336 | 5.110 |

At four probes the scalar to width-16 ratio for second-seed lookups
was 1.19–1.20 across processes. At n = 7 it was
0.95–0.96, where width 16 uses the scalar tail throughout.
Insertion still serializes colliding writes.

### Normalization and arithmetic

| Operation | Kiln | Boost |
|---|---:|---:|
| Normalize | 19.702 | 63.930 |
| Add | 21.932 | 57.063 |
| Multiply | 36.760 | 95.587 |

These rational measurements include normalization of the output
after cancellation. The bounded input distribution ensures that
Boost's fixed-width intermediates remain in range.

## Paired measurements

Link the earlier native variants described above and their replacements
in the same executable. Use the same datasets, repetition counts and
consumers. For GCD, seed the same generator with 20261223 and take
the upper 63 bits from successive pairs of draws. Sum their greatest
common divisors. Use four probes and the second seed for the Bloom
lookups. Alternate the first implementation with each sample. Run
one warmup process and three measured processes, each discarding
two samples and retaining nine per setting. All 3,240 samples passed
the checksum checks.

The first two columns are median ns per element across 27 samples at
n = 65,539. The range is the smallest to largest ratio of the two
medians computed separately in each process. Values above one favor
the replacement.

| Workload | Earlier | Current | Ratio |
|---|---:|---:|---:|
| GCD | 315.353 | 122.601 | 2.571–2.574 |
| Normalize | 82.904 | 46.322 | 1.788–1.791 |
| Add | 113.341 | 48.827 | 2.320–2.331 |
| Multiply | 154.697 | 82.367 | 1.876–1.885 |
| Pack three-valued states | 17.749 | 0.262 | 65.973–68.391 |
| Build filter, two lanes | 4.911 | 5.127 | 0.952–0.961 |
| Build filter, 16 lanes | 4.292 | 3.189 | 1.345–1.399 |
| Look up keys, four lanes | 4.735 | 2.798 | 1.679–1.695 |
| Look up keys, 16 lanes | 3.474 | 2.643 | 1.313–1.316 |

The largest difference came from grouping 32 states into bit masks
and writing whole groups into the two planes. At seven states the
ratio fell to 1.50–1.55. The 32-bit partial products for Bloom
addresses helped wide groups. Two-lane insertion regressed by about
5%, and one-lane builds stayed within 0.5%. The scalar and grouped
paths share one layout. Keep the explicit width parameter so the
caller can measure the relevant combination of inserts and lookups.

## Validation and next work

Shared binary GCD and doubled integer types keep the fraction and
checked-integer interfaces small. The filters and ternary columns
reuse existing bitset storage. The next group can use the same
checked-size discipline for array storage and the existing compressed
matrix representation for sparse products. Avoid specializing tensor
extents at compile time. Dynamic sizes allow one compiled routine per
rank, element type and chosen SIMD width.

Intel passed 19 new and 31 related cases. Generic x86-64 ran 22 cases.
All 13 invalid instantiations were rejected. Source and
package examples agreed. Cross builds targeted generic AArch64,
Cortex-A78 and Zen 5. Execution on blue0 remains pending.

The isolated Intel run built a 4,276,297-byte package, up 74,373
bytes from [wave six](review-wave06.md). Formatting preserved all
1,084 Mojo files. All 324 test tasks passed with 1,625 cases across
321 summaries and three assertion-only tasks. All 322 examples ran.
The existing linked-deque unused-variable warning remains. The
source manifest SHA-256 was
`1506369e5f150eb32b762f1aab1f4250eaa484e3ba7e07cd7a321fa14ebf3b3c`
and the files still matched at the end.
