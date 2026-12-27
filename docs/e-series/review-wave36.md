# E141–E144 · Tail generation

[API](../tail-sampling.md) · [Comparison](../references.md#tail-sampler-panels) · [Driver](../../benchmarks/tail_sampling.mojo)

## Coordinate checks

The t statistic divides z by √(χ²/df). Use logarithms if the
ratio overflows or could lose relative precision near underflow.
For Weibull use the cumulative hazard −log1p(−u). At shape ½,
multiply the scale by the hazard before multiplying by it again.
Squaring the hazard first can underflow, for example when
u = 10⁻²⁵⁰ and scale = 10³⁰⁰. The maximum uses the shared affine
location transform on −log(−log(u)).

For inverse Gaussian the two positive roots have product μ² and
sum 2μ + μ²z²/λ. Let t = |z|√μ/(2√λ). Rationalizing the smaller
root gives μ/(√(1 + t²) + t)². For t > 1 divide both terms in
the denominator by t and evaluate the numerator using √λ/|z|.
The root can be representable even when its ratio to μ underflows.
The selection compares the next unit to 1/(1 + smaller/μ).

The native suite uses direct `std.math` formulas, the sum and
product identities, paired seeds and a 32,768-draw moment model.
The pinned standard library provides elementary math and basic
random sources. The public transforms and caller-owned sequence
support a separate deterministic check. Share 53-bit units with
Boost.Random for Weibull and odd multiples of 2⁻⁵³ for Gumbel.
All 294,912 draws per law and the next underlying MT19937 words
passed. Compare Student and inverse Gaussian to 113-bit formulas
on 65,536 triples of binary64 inputs, including 5,440 Student
overflows. No branch threshold fell within 10⁻¹⁴ of a test unit.

The predeclared absolute bound was 3 × 10⁻¹² times the larger of
the absolute target and absolute location, plus 8 × 10⁻³²³.
Fractions used were at most 0.055 for Student, 0.003 for Weibull,
0.031 for inverse Gaussian and 0.290 for Gumbel. These observations
cover the recorded inputs. Very small shape parameters can magnify
rounding in a Weibull hazard near one.

## Distribution checks and timing

Use the [same cumulative counts, bins and moments](review-wave35.md#statistical-comparison)
on 131,072 observations in each of 44 settings per library.
For Student, check the mean for df > 2 and the centered second
moment for df > 4. Every setting passed. The largest fractions
of the statistical budgets were 0.408 for Kiln and 0.429 for
Boost. Normal and gamma proposals differ across implementations.

Use the [count timing protocol](review-wave34.md#measurements),
with preallocated binary64 output and observable sums. All 1,260
checksums were stable within the respective executable. Median ±
median absolute deviation in ns for 4,099 draws.

| Law | Kiln | Boost |
|---|---:|---:|
| Student 0.125 | 411,754 ± 733 | 103,134 ± 89 |
| Student 1 | 235,639 ± 641 | 141,137 ± 167 |
| Student 8 | 217,145 ± 272 | 235,420 ± 87 |
| Weibull 0.5, 2 | 48,714 ± 33 | 55,507 ± 40 |
| Weibull 2, 3 | 49,439 ± 29 | 55,492 ± 74 |
| Weibull 3, 4 | 171,809 ± 67 | 55,482 ± 44 |
| Inverse Gaussian 1, 2 | 169,856 ± 501 | 148,986 ± 253 |
| Inverse Gaussian 10, 1 | 160,362 ± 170 | 131,059 ± 106 |
| Gumbel 0, 1 | 77,982 ± 290 | 34,554 ± 67 |
| Gumbel 500, 40 | 78,225 ± 156 | 34,442 ± 40 |

The original general power path for Weibull 0.5 took
174,255 ± 43 ns. The product path above passes the same accuracy
budgets. The final executable text measured 50,412 bytes.

## Four-wave review

The four analytic laws in Wave 33 reused direct probability
tails, quantile inversion, mixture weights and checked batch
semantics. The following twelve generators share one
`RandomSampler` policy, input engine contract and ordered span
writer. Count and continuous draws share gamma proposals and
open-unit primitives. SIMD across dependent rejections would
change stream consumption. Keep scalar order and expose separate
deterministic transforms for externally prepared inputs.
The E-series now covers all 144 assignments. Remaining gaps include
unbounded tail simulation, more general mixture policies and
separate streams for parallel consumers.

## Integration

Eight focused tasks took 4.5 seconds on four workers. Eight
package clients took 4.2 seconds on five. Formatting left 1,397
files unchanged. The package grew from 5,281,207 bytes after
E128 to 5,397,145 after E144 with the same lock. Compilation
rejected invalid engines and an integer destination span.

All 814 tasks passed in 318.6 seconds with seven workers. The
408 test runners reported 1,995 passing cases and three successful
standalone runners. All 406 examples passed. Generic x86-64 passed
the 12 focused tests. The eight clients and benchmark compiled for
generic AArch64 without execution. Link checks covered 621 relative
links. Intel and Arm execution are pending.
