# E241–E244 · Conditioning and convergence

[Contracts and proofs](../conditioning.md) · [Boost.Math panels](../references.md#boostmath-conditioning-and-convergence) · [Driver](../../benchmarks/conditioning.mojo)

## Review

The summation state and sparse products now share digit normalization,
and the exact ratio path shares integer rounding with BigRational.
The new evaluation diagnostic preserves the adaptive derivative's
status and budget. It also accepts independent first-order jet lanes.
Complete elliptic integrals and the new arithmetic–geometric mean
share their paired update. Centered fractions reuse integer division
and retain signed coefficients beyond Int64.

All four examples and 22 cases ran from source and package on the
two Linux x86-64 hosts. AMD also ran generic x86-64 and AddressSanitizer
builds. All eight clients compiled to AArch64 Linux objects. Execution
on Arm is unverified. Separate compile probes rejected a summation
width of 16, an invalid derivative order and side, writing borrowed
coefficients and using them after owner replacement. A further 16,384
finite triples matched exact rational rounding for the product ratio.
The [panel record](../references.md#boostmath-conditioning-and-convergence)
gives the input domains and numerical budgets.

## Measurement method

Use the [wave 59 hosts and compiler flags](review-wave59.md#reproduction),
with `benchmarks/conditioning.mojo` and the Boost.Math headers above.
Use CPU 3 on each idle host, one process at a time. Run three processes
per driver with two warmup and seven timed samples each. For n = 7,
33, 257, 4,099 and 65,537 each sample repeats the operation
max(1, ⌊B/n⌋) times. Construct inputs before timing and offset each
span by one element. The inputs are deterministic without a seed.

For i from 0 to n−1 use s = −1 at multiples of four, +1 otherwise.
Let x = 1/2 + (i mod 32)/32. Include result creation and destruction.
Keep all results live. All 5,670 timed samples passed checksum checks.

* Accumulate s(1+i mod 17) into a fresh state, then separately measure
  building and querying its condition number. Keep the state and count,
  or consume the condition. B = 32,768. Boost uses Kahan mode. Exact
  aggregation and merge support cost additional work.
* For f(x) = x² estimate conditioning pointwise with default finite
  differences, and separately evaluate jets into a list. B = 4,096.
  Consume all estimates. Boost's default derivative has a different
  sampling contract from Kiln's bounded adaptive routine.
* Evaluate AGM into a new list with y = 1/8 + (7i mod 29)/32 and
  B = 32,768. Also test y = 2^(−601−(i mod 401)) with B = 4,096.
  Only the ordinary case uses the double Boost adapter. Consume the
  endpoint sum. Quantize floating checksums to nearest 1/1024.
* Expand (i mod 65)−32 + s·2^(−1−(i mod 20)) into centered fractions,
  retaining each and consuming the term count. B = 1,024. Both give
  two terms. Kiln constructs arbitrary-precision integers and Boost
  uses Int64 coefficients with floating arithmetic.

## Timings

Median nanoseconds per operation on 4,099 elements, with median
absolute deviation in parentheses. Empty cells indicate configurations
outside this comparison. The scalar column includes width one.

| Host and operation | Scalar | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|
| AMD accumulate | 14,043 (28.7) | 14,323 (14.3) | 14,375 (17.1) | 6,052 (1.4) |
| AMD build and query | 13,987 (88.7) | 14,552 (10.0) | 14,588 (10.0) | 6,055 (1.4) |
| AMD adaptive | 167,924 (1,562.0) |  |  | 11,387 (20.0) |
| AMD jet | 44,127 (29.0) | 51,568 (60.0) | 51,738 (251.0) |  |
| AMD AGM | 33,803 (100.3) | 13,515 (20.1) | 6,719 (45.9) | 26,679 (10.0) |
| AMD wide AGM | 169,946 (61.0) | 152,390 (50.0) | 136,717 (21.0) |  |
| AMD fractions | 763,482 (20,491.0) |  |  | 89,324 (49.0) |
| Intel accumulate | 15,118 (110.4) | 30,471 (27.6) | 30,077 (97.3) | 6,594 (184.9) |
| Intel build and query | 15,412 (134.7) | 30,753 (52.4) | 30,431 (113.7) | 6,416 (3.7) |
| Intel adaptive | 214,052 (795.0) |  |  | 10,965 (49.0) |
| Intel jet | 72,723 (113.0) | 88,099 (238.0) | 85,854 (585.0) |  |
| Intel AGM | 27,911 (637.3) | 14,012 (171.9) | 13,594 (256.7) | 21,796 (195.4) |
| Intel wide AGM | 119,600 (2,089.0) | 144,393 (482.0) | 194,670 (7,247.0) |  |
| Intel fractions | 731,156 (8,171.0) |  |  | 61,451 (6,385.0) |

Wider AGM updates helped in the ordinary range on both hosts. At
n = 33 the width-one and width-eight medians were 241 and 81 ns on
AMD and 212 and 147 ns on Intel. The wide-input preparation works
lane by lane and width eight was slower than one on Intel at n = 4,099.
Accumulation similarly needs indexed digit updates, and exact jet
ratios use scalar integer division. Keep width one as default. The
Intel runs showed substantial variation late in the largest case,
so use local measurements when selecting a width.

Mojo driver builds took 2.14 s (107,824 text bytes) on AMD and
3.73 s (112,481 bytes) on Intel. Peak native process RSS in timed
runs reached 19,456 and 30,144 KiB respectively. Build times are
single observations. In a separate Intel GDB probe at width four,
trace `KGEN_CompilerRT_AlignedAlloc` after input setup. Accumulating
one −1 and sixteen ones and estimating x² at 1.5 used no list
allocations. The exact ratio query requested eight buffers of 8
through 20 bytes. On 17 ones, jet and AGM (paired with twos) each
requested one 136-byte output. Expanding 1.25 requested twelve
buffers totaling 152 bytes. These counts exclude runtime activity
outside the Mojo list allocator.
