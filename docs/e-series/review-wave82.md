# E325–E328 · Threshold tails

[API and derivation](../threshold-tails.md) · [Boost.Accumulators and Multiprecision comparisons](../references.md#boostaccumulators-threshold-tails) · [Driver](../../benchmarks/threshold_tail.mojo)

## Evidence

Strict peak selection and counts matched all 302,890
external fields. The 6,144 empirical moments and 4,096
parameters passed the long-double comparisons. On
extreme inputs 40,875 exact integer reference fields
agreed by bits or error, including 85 overflow fits.
The final kernel passed 245,760 quantile and return
level checks at a maximum scaled error of 4.67×10⁻¹⁶.
A separate 100-digit reference covered 10,080 rows,
including subnormal probabilities and finite endpoints.
The tests also exercise both directions, ties, high
counts, atomic rejection after thousands of samples
and endpoint cancellation. Separate builds rejected
width 32 for updates, width 16 for levels and a merge
of tails with different directions.

At `e914623` the complete locked AMD wave passed 3,537
cases, three standalone runners, 794 examples and eight
new package consumers. Intel passed focused checks
throughout, including the final moment and level suites,
and ran all eight package consumers with 22 cases.
All eight clients passed AddressSanitizer and generic
x86-64 on AMD and compiled to AArch64 Linux objects.
Arm execution remains unverified.

## Reproduction

Use the [wave 59 hosts and builds](review-wave59.md#reproduction)
and [pinned headers](../references.md#boostaccumulators-threshold-tails).
Use binary64 on both sides, three processes per driver,
C++ first in pair two. Discard two warmup batches and
time seven batches per process on CPU 3. Report median
± median absolute deviation in ns per complete operation
over 21 samples. A timing batch uses 1+floor(16384/n)
iterations except for the fit, which uses 256.

For each n = 257, 4099 and 65539 and each cutoff
r = 1, 8, 15, restart the unsigned 64-bit state at
20261230. Advance before every sample by multiplying
by 6364136223846793005 and adding 1442695040888963407
modulo 2⁶⁴. Use one plus bits 40–51 divided by 32.
For r = 8 multiply by 16 when bits 32–34 are zero.
Make the value positive when the top four bits are
below r, negative otherwise. Replace every seventeenth
value by zero starting at index zero. Call the three
streams sparse, mixed and dense.

* Update includes a fresh upper-tail state at u = 0 and
  n inserts. Compare with `pot_quantile<right>` using
  `pot_threshold_value`. Retain the state. Consume n+k,
  with peak count k precomputed for the Boost checksum.
  Boost accumulates ordinary floating moments. Kiln's
  fixed arrays hold the exact sums.
* Time ordered selection separately, retaining the
  returned list and consuming k. The external estimator
  has no equivalent operation.
* Fit from a prepared state. Copy the Boost accumulator
  before extraction because extraction overwrites its
  sums. Recover the conditional scale as in E327.
  Consume the integer part of 64(β+ξ)+0.375.
* For levels reuse the fitted law, including a cached
  extraction in Boost. Allocate n results for periods
  2^(7+i mod 17), using upper quantiles 1−1/T in Boost.
  Consume the integer part of 16 times the sum plus
  0.375. The separate bounded run uses u = −10,
  p = 1/2, ξ = −1 and β = 10 and the absolute sum.
  No matching direct model constructor was used in Boost.

All 5,796 samples matched their checksum groups. The
individual comparisons above check much more than the
timing reductions.

## Measurements

Rows use n = 65,539 unless shown otherwise. Selection,
fit and ordinary levels use the mixed stream.

| Operation | AMD 1 | AMD 4 | AMD 8 | AMD 16 | AMD Boost | Intel 1 | Intel 4 | Intel 8 | Intel 16 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Mixed 257 | 1179 ± 1 | 144 ± 0 | 116 ± 1 | 101 ± 0 | 236 ± 0 | 965 ± 80 | 156 ± 1 | 159 ± 2 | 175 ± 0 | 213 ± 5 |
| Sparse | 40892 ± 701 | 23235 ± 40 | 12659 ± 20 | 12609 ± 10 | 26019 ± 1011 | 61750 ± 1002 | 22104 ± 106 | 21228 ± 136 | 30162 ± 114 | 49475 ± 264 |
| Mixed | 316027 ± 2875 | 23275 ± 40 | 12639 ± 19 | 12629 ± 10 | 191108 ± 3875 | 321121 ± 852 | 23843 ± 122 | 21417 ± 37 | 30444 ± 70 | 218913 ± 1451 |
| Dense | 272251 ± 641 | 23286 ± 40 | 12659 ± 30 | 12639 ± 20 | 128363 ± 89 | 391460 ± 690 | 22101 ± 135 | 21644 ± 284 | 30444 ± 108 | 114815 ± 83 |
| Select | 212752 ± 3005 | 64097 ± 8293 | 40542 ± 7312 | 25468 ± 2773 | — | 244491 ± 1309 | 103211 ± 927 | 75144 ± 2380 | 65545 ± 1189 | — |
| Fit | 663 ± 5 | — | — | — | 25.62 ± 0.12 | 664 ± 6 | — | — | — | 20.53 ± 0.07 |
| Levels | 2014001 ± 1462 | 433374 ± 631 | 232011 ± 321 | — | 632795 ± 630 | 1288288 ± 2860 | 630039 ± 2172 | 466071 ± 986 | — | 465023 ± 233 |
| Bounded | — | 253222 ± 320 | — | — | — | — | 360988 ± 1672 | — | — | — |

Relative to `9fc3a7b`, checking for exact grid blocks
reduced width-eight mixed updates from 230,287 to 12,639
ns on AMD and 661,584 to 21,417 ns on Intel. The original
Intel median includes variable clock conditions with a
297,456 ns minimum. This input deliberately qualifies for
the grid. Off-grid data can pay for a failed probe before
falling back to individual terms. The separate fused
endpoint calculation reduced bounded width-four time
from 10,387,040 to 253,222 ns on AMD and 10,934,580 to
360,988 ns on Intel. For ordinary levels width eight was
close to Boost on Intel. Recovering a fit from exact sums
cost substantially more than the floating estimator.

## Storage

Repeat the allocation probe with 257 observations
(i mod 65)−32, an upper threshold of zero and periods
128+i. Both hosts recorded no dynamic allocations for
width-eight updates or for three scalar model queries.
Width-eight selection used eight allocations requesting
2,040 bytes in total. Reading all three moments used
30 allocations requesting 564 bytes and fitting used
25 requesting 776 bytes. The coarser lower bound on
the first occupied digit after grouping can increase
query scratch. Before grouping those reads took 26
allocations requesting 320 bytes and fitting used 25
requesting 496 bytes. Width-four return levels allocated
one 2,056-byte list. Intel heaptrack reported 2,117
allocation calls and 2.70 MB peak heap across the whole
Boost driver. Build figures include all measured widths.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.13 | 407624 | 104749 | 13824 |
| AMD Boost | 0.89 | 343300 | 14893 | 12032 |
| Intel Kiln | 3.92 | 437172 | 110670 | 21768 |
| Intel Boost | 0.95 | 494888 | 14282 | 13564 |
