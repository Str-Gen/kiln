# E101–E104 · Positive continuous distributions

[API, cost and stability](../positive-distributions.md) · [Reference procedure](../references.md#positive-distribution-panels) · [Driver](../../benchmarks/positive_distributions.mojo)

## Coverage and checks

The new laws add density, direct lower and upper probabilities, both
inverses and batches. The earlier normal law gains the same interface
through the lognormal work. It retains its tail conventions and counts
as an extension to C33. Gamma evaluation reuses the bounded regularized
kernels. There is one [batch interface](../../src/datastructures/continuous_distribution.mojo)
for all five laws. A separate unit-interval law in the tests implements
the three required kernels without using any of the built-in laws.

Native tests compare `exp`, `expm1`, `log1p`, `erf` and `erfc` from
the pinned standard library. Other checks include integer-shape gamma
sums, the shape-one reductions, change of variables, direct upper tails,
zero limits, invalid parameters, lifetime independence and subspans.
The four new runners and the extended C33 runner reported 30 cases.
Four invalid widths and an incomplete law failed compilation as expected.

The tolerance fixed before evaluation was 2e−11 relative plus eight
minimum subnormal steps. For normal quantiles within one unit of zero,
use 2e−11 absolute. Match infinite results exactly. On 10,280 inputs
all 205,600 outputs at widths 1, 2, 4 and 8 met the allowance against
113-bit Boost.Math. Peak error used under 4.43% of that allowance.
Each width agreed with the others. At width one the default double
comparison differed beyond tolerance on 80 gamma and 67 Weibull
lower quantiles, plus two lognormal densities. For shape 0.25, scale
1e120 and p ≈ 8.1993e−78 the double gamma reference gave zero.
Rescaling in log space recovers a quantile near 3.05067e−189.

The additional scale panel checked 57,600 scalar results. Initially
two gamma quantiles missed the threshold. For shape 1.001, scale
1e300 and p = 2⁻¹⁰⁶², the unit-scale quantile is subnormal. Multiplying
the rounded result by scale gave 4.223767206296817e−20. Including
the scale before rounding raised this to about 4.2237932821403865e−20.
All final comparisons passed, including 240 cases resolved separately
when the 80-decimal-digit reference failed to return a numerical value.
These measurements give empirical coverage. Near a steep transition a
small error in standardization can change a tail substantially.

## Timing

Use binary64 on Linux AMD Threadripper PRO 9955WX, logical CPU 3,
AVX2 and AVX-512F. Build with Mojo 1.3.0 (421b1046), default O3,
`--fp-mode contract=off -I src`. GCC 13.3 used C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. ISA choices differ.
Use groups 0, 1, 3 and 7 from [the generator](../../benchmarks/positive_inputs.mojo)
and n = 13, 67, 1,027. Construct laws and inputs before timing, allocate
and release the full result in the timed call. For a pair use one Kiln
tail call and both Boost CDF calls. Rotate widths and keep all lists
live. Consume `abs(x)+x/4` or `lower+3*upper` at first, middle and last.
Use max(2, floor(512/n)) calls per sample and two warmups followed by
seven retained samples in each of three processes. All 16,128 final
Kiln and 4,032 Boost checksums passed a relative 1e−11 plus 1e−321
smoke comparison. Full point results were checked separately.

Medians ± median absolute deviations in microseconds per 1,027 queries,
group 0 unless indicated.

| Query | Width 1 | Width 4 | Width 8 | Boost double |
|---|---:|---:|---:|---:|
| Exponential density | 7.44 ± 0.03 | 1.37 ± 0.01 | 1.09 ± 0.00 | 3.10 ± 0.01 |
| Exponential tails | 7.88 ± 0.01 | 2.43 ± 0.01 | 2.01 ± 0.01 | 8.60 ± 0.01 |
| Gamma density | 25.12 ± 0.04 | 4.95 ± 0.01 | 3.06 ± 0.01 | 24.13 ± 0.05 |
| Gamma tails | 111.20 ± 0.04 | 41.87 ± 0.10 | 28.70 ± 0.04 | 63.21 ± 0.19 |
| Gamma tails, shape 1,024 | 131.30 ± 0.05 | 32.21 ± 0.01 | 18.60 ± 0.01 | 401.80 ± 1.06 |
| Gamma quantile | 700.99 ± 0.22 | 285.85 ± 0.21 | 163.65 ± 0.21 | 178.60 ± 0.16 |
| Gamma survival inverse, group 1 | 714.43 ± 0.11 | 340.55 ± 0.32 | 234.40 ± 0.32 | 286.87 ± 0.32 |
| Weibull density | 45.50 ± 0.03 | 8.86 ± 0.01 | 4.87 ± 0.01 | 20.28 ± 0.01 |
| Weibull tails | 52.10 ± 0.04 | 11.80 ± 0.01 | 7.26 ± 0.01 | 27.55 ± 0.01 |
| Weibull quantile | 49.50 ± 0.01 | 6.58 ± 0.01 | 3.77 ± 0.00 | 16.55 ± 0.01 |
| Lognormal density | 20.65 ± 0.01 | 3.49 ± 0.01 | 2.55 ± 0.01 | 8.24 ± 0.01 |
| Lognormal tails | 52.16 ± 0.12 | 10.74 ± 0.01 | 6.08 ± 0.00 | 44.26 ± 0.02 |
| Lognormal quantile | 151.71 ± 0.07 | 61.44 ± 0.02 | 32.17 ± 0.01 | 13.09 ± 0.01 |

The general inverse-error kernel remains more expensive than Boost's
lognormal quantile here, even at width eight. Sharing normal code
reduced benchmark text from 416,197 to 415,909 bytes. It left the
ordinary scalar lognormal tail time close to the prior 53.05 µs.

## Build and verification

Staged source `d999acc5dd2eb406c6030bba790a116b69fa584f` kept the
locked environment. Formatting left 1,276 files unchanged. The package
grew by 31,059 bytes to 5,071,443. The five runners and five examples
compiled and ran in 7.6 s from source and in 7.6 s as package clients.
AMD passed all 368 runners and 366 examples, with 1,874 cases in
365 summaries and three additional assertion programs. Generic x86-64
ran all 30 focused tests. Linux AArch64 compilation produced objects
for ten clients and both benchmarks. This wave did not execute on ARM
or the Intel launch host.
