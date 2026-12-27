# E125–E128 · Noncentral laws

[API and formulas](../noncentral-distributions.md) · [Reference procedure](../references.md#noncentral-distribution-panels) · [Driver](../../benchmarks/noncentral_distributions.mojo)

## Reference checks

The pinned standard library supplies `erfc`, elementary functions,
lists and SIMD. Reuse Kiln's beta and gamma tails, Gaussian queries,
Gauss nodes and compensated sums. Directly test the zero-shift
reductions against all four existing central laws. Independent
checks include a sum of 96 central components, the square of a
shifted normal, the beta fraction for F, a closed form with second
beta shape one, the t square identity against F, reflection and a
two-degree conditional integral.

For 3,104 parameter and query rows, compare density, both tails
and both inverses at widths 1, 2, 4 and 8. Require absolute error
at most 2e−10 times the reference magnitude plus eight minimum
subnormals. Use max(1, absolute reference) for the inverse scale.
Require matching infinity signs. All 62,080 checks passed against
the references detailed below. Results agreed exactly across these
widths on this panel.

* Use 113-bit Boost on ordinary cases. In width one, 186 available
  double results differed beyond tolerance, including 179 F upper
  inverses. The other seven were underflowed values from the beta
  and chi-squared laws.
* F upper inverses in groups 4 and 5 can require retaining a tiny
  distance from one. Of 194 comparisons, 137 exceeded tolerance
  even at 113 bits. At degrees (7.5, 2.25), noncentrality 6.25 and
  upper probability about 6.329e−108, this reference gave 1.558e33.
  A 160-decimal-digit rerun gave 3.849e95. Kiln agreed with the
  higher precision on all 194 rows. The peak error used less than
  0.02% of the budget.
* Some noncentral t reference calls stalled at very small
  probabilities. With a two-second per-row cutoff in the affected
  group, 66 rows lacked results. Compare all 776 rows with a
  separate long double integral and bisection. The 3,550 available
  113-bit values agreed with that model to within 1.25e−15 in
  the scaled metric. Use the integral for the missing 330 values.

## Additional panels

A second t model integrates the conditional normal density and
probabilities over L = log(√(V/ν)) for chi-square V. With a = ν/2
its log density in L is log 2 + a log a − a − log Γ(a) +
a (2L − expm1(2L)). Use 20-point long double Gauss panels, decreasing
the log step to keep the change in radius below two and in the
active normal argument below three. Bound L below by −(800+a)/ν
and the radius √V above by √ν + 48. When √ν > 48 also truncate
below √ν − 48.

At degrees 0.125, 0.3, 1.1, 7.99, 8.05, 31, 100, 1,000, 10,000
and 100,000, use shifts 0.125, 4, 8, −12, 24 and −40. Evaluate 22
points including both signs, zero, shift ±1, 10⁵, 10⁸⁶ and 10³⁰⁴.
The initial grid missed 105 of 3,960 checks. Additional quadrature
near zero and the shifted peak restored agreement.

At degrees 1/32, 1/8, 1/2, 1.1, 3, 7, 9, 16, 30 and 128, use
shifts 4.5, 7.75, 9.25, 12.5, 19, 25, 40, 60 and 96 and x equal
to 1 through 30 thirty-seconds of the shift. A steep transition
still caused 108 failures among 8,100 results. Conditioning on the
normal numerator in that regime and scaling products before their
final rounding fixed these. The largest error used 8.64% of the
budget. A separate set of 2,420 inverse queries through 10⁵ degrees
gave 108 infinities. For the finite values the largest relative
round-trip error was 4.46e−11.

For the other three laws use squared normals, unit-shape beta
identities, their F transform and inverse round trips, with
noncentralities from 1e−200 to 50,000. Fourteen subnormal checks
initially failed because the recurrence stalled at the smallest
floating-point step. Raising the common scale of long recurrences
by exp(320) restored agreement on all 15,104 checks. These grids
give evidence for specific regimes. They do not prove a global
error bound.

## AMD timing

Use Mojo 1.3.0 (`421b1046`), `--fp-mode contract=off` and g++ 13.3
C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Pin one logical CPU on a Threadripper PRO 9955WX. The [shared
driver](../../benchmarks/law_timing.mojo) rotates widths over groups
0, 1, 3 and 7 at lengths 13, 67 and 1,027. Take two warmups and
seven measurements in each of three processes, with max(2,512//n)
batches per measurement. Construct the law once. Include result
allocation and consumption. All 16,128 Mojo and 4,032 Boost
checksums passed. Medians ± MAD in µs for 1,027 group 0 values follow.

| Query | Width 1 | Width 8 | Boost double |
|---|---:|---:|---:|
| Beta density | 138.12 ± 0.06 | 16.23 ± 0.01 | 118.91 ± 0.16 |
| Beta tails | 319.82 ± 0.16 | 43.32 ± 0.03 | 267.44 ± 0.38 |
| Beta lower inverse | 1749.40 ± 0.46 | 234.79 ± 0.51 | 1450.38 ± 2.03 |
| Beta upper inverse | 1750.07 ± 0.45 | 234.70 ± 0.37 | 1466.42 ± 2.83 |
| Chi-squared density | 126.12 ± 0.03 | 12.61 ± 0.01 | 22.81 ± 0.05 |
| Chi-squared tails | 343.57 ± 0.21 | 60.46 ± 0.05 | 243.79 ± 0.48 |
| Chi-squared lower inverse | 2199.94 ± 1.03 | 412.39 ± 0.16 | 1149.44 ± 0.61 |
| Chi-squared upper inverse | 2200.50 ± 0.93 | 412.66 ± 0.15 | 1151.56 ± 0.52 |
| F density | 129.36 ± 0.12 | 14.49 ± 0.01 | 115.40 ± 0.26 |
| F tails | 330.16 ± 0.21 | 48.82 ± 0.02 | 354.42 ± 0.19 |
| F lower inverse | 1885.28 ± 0.47 | 276.56 ± 0.24 | 1789.97 ± 1.00 |
| F upper inverse | 1886.00 ± 0.38 | 277.23 ± 0.20 | 1833.55 ± 1.12 |
| Student ratio density | 394.75 ± 0.22 | 51.59 ± 0.03 | 127.89 ± 0.26 |
| Student ratio tails | 3463.96 ± 0.68 | 411.55 ± 0.14 | 3082.20 ± 2.01 |
| Student ratio lower inverse | 19132.63 ± 3.10 | 2759.09 ± 1.37 | 5663.91 ± 2.45 |
| Student ratio upper inverse | 19130.11 ± 4.11 | 2758.64 ± 2.44 | 5670.58 ± 3.15 |

The signed t quadrature is expensive for scalar inverses. For
example the upper inverse took about 19 ms at width one and
2.76 ms at width eight, compared with Boost's 5.67 ms for this
group. These figures exclude the initial tables and use one CPU
and compiler pair. Native benchmark text measured 991,291 bytes.

## Integration

Eight source tasks took 8.3 seconds with four workers. Eight
package clients took 7.6 seconds with five workers. The package
measured 5,281,207 bytes. Formatting left 1,350 files unchanged.
The lock stayed unchanged. Invalid-width probes rejected zero at
the standard library and 16 and 32 at the shared distribution check.

All 782 tasks passed with seven workers in 304.3 seconds. The
392 runners include 1,942 reported tests and three standalone
checks, alongside 390 examples. Generic x86-64 repeated the 14 new
tests successfully. The new runners, examples and benchmark compiled
for generic Linux AArch64. No Arm execution or Intel run is claimed.
Blue1 retains the earlier unused loop variable warning in the deque
test. The companion branch includes the correction.
