# E129–E132 · Specialized distributions

[API and formulas](../specialized-distributions.md) · [Reference procedure](../references.md#specialized-distribution-panels) · [Driver](../../benchmarks/specialized_distributions.mojo)

## Independent checks

The pinned standard library supplies `expm1`, `erfc`, elementary
functions, spans and SIMD. Reuse Kiln's gamma tails, Gaussian
quantiles, compensated sums and quadrature nodes. The existing
inverse chi-squared distribution already represented the reciprocal
gamma family. Move its kernels under the shape and scale API and
add logarithmic density and both logarithmic tails. Retain the
chi-squared parameterization, including separately scaled factors.

Native tests compare inverse gamma to the reciprocal exponential,
an integer-shape formula and a large-shape fixture. Check passage
probabilities with two normal terms and integrate the density and
first two moments independently. For a mixture, use a quadratic
inverse for rates one and two, a single active phase and a median
that balances two tiny probabilities. Check angular normalization
and circular variance on a 4,096-point midpoint grid. Include the
uniform limit, reflection and concentrations beyond the range of
a direct exponential.

The first mixture inversion stalled at a rounded probability of
one half between rates 1e−125 and 1e125. The two sides of the
median equation were about 5.55e−17 and 3.74e−249. Separating
constant terms in the residual restored agreement for either order
of the rates. For repeated maximum finite rates, a rounded density
sum could overflow. Redo a nonfinite sum at half scale and use the
largest rate as a proven upper bound. Exercise one through 64 equal
phases and weights with a ratio below the binary64 exponent range.

## Reference checks

Check 97 points in each of eight groups for four laws. Compare
density, both probabilities and both quantiles at widths 1, 2, 4
and 8. Require absolute error at most 2e−11 times the reference
magnitude plus eight minimum subnormals. For inverses use the
larger of the magnitude and a natural scale, respectively b, μ,
the reciprocal of the minimum rate or one radian. Compare signs
of infinities. All 62,080 checks passed and the widths agreed
exactly on this panel.

The primary reference uses Boost.Math with 113-bit significands.
Two inverse checks required extra work.

* For the inverse Gaussian, remove the mean as a unit and invert
  each Boost CDF or complemented CDF directly. Bisect log(x/μ)
  on [−100,100] for 82 steps and restore μ. Of 1,552 original
  inverse results, 134 lower and 36 upper values differed from
  this solve beyond the budget. At μ = 1e−105 and λ = 2e−105 the
  original quantile returned zero at p ≈ 0.164397. The rescaled
  solve and Kiln give about 4.291104748930233e−106.
* At κ = 0.0001, Boost's angular inverse returned no finite
  answer for 84 probabilities per tail below 1.35e−44. The density
  is at least exp(−2κ)/(2π) everywhere on the interval. Each
  missing quantile is within 1e−40 radians of the appropriate
  endpoint. Check those limits separately.

Record Boost double differences separately. On width one there
were 24 inverse gamma densities and 12 upper inverses, 131 inverse
Gaussian densities, 30 survivors and 231 inverses on each side,
four mixture densities and 24 lower inverses, plus 92 angular
inverses on each side outside the budget. These include nonfinite
reference values at extreme scales.

## Extended grid

Check three outputs per row. Use the same error budget with a unit
floor for logarithmic results. All 44,346 results agreed with
Boost.Math at 80 decimal digits. The 113-bit build had 312 deviations
on small inverse Gaussian survivors. For example, at mean 1, scale
1e−24 and x = 1.296e27 it gave 6.4455502995533e−311, while the
higher precision and Kiln give about 6.4447440742923e−311.

* Use s = 1, 1e−120 and 1e120. For inverse gamma log density and
  log tails, take shapes 0.001, 0.125, 1, 2.5, 31, 34, 512 and
  5,000. Set scale s and use x = s times 2^(11i), i = −48…48.
* For inverse Gaussian density and tails take μ = s and λ = ks
  for k = 1e−24, 1e−12, 1e−8, 0.001, 0.125, 5, 50, 1e4 and 1e10.
  Use i = −100…100 at s times 2^i and s times
  (√(1+t²)+t)² for t = 0.2i/√k. Form the latter by reciprocal on
  the negative side.
* For the angular density, upper tail and circular variance use
  center zero, κ = 1e−5, 0.5, 1, 1.001, 8, 64, 1,000, 1e4, 1e8
  and 1e12. Take the 160 interior points dividing the range from
  zero to min(π,40/√κ) into 161 equal parts.

## AMD timing

Use Mojo 1.3.0 (`421b1046`) with `--fp-mode contract=off` and
g++ 13.3 C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Pin a logical CPU on a Threadripper PRO 9955WX. The [shared
driver](../../benchmarks/law_timing.mojo) rotates widths over groups
0, 1, 3 and 7 at lengths 13, 67 and 1,027. Take two warmups and
seven measurements in each of three processes, with max(2,512//n)
batches per measurement. All 16,128 Mojo and 4,032 Boost checksums
passed. Medians ± MAD in µs below include allocation and consumption
for a group 0 batch of 1,027.

| Query | Width 1 | Width 8 | Boost double |
|---|---:|---:|---:|
| Inverse gamma density | 30.69 ± 0.10 | 2.99 ± 0.01 | 25.74 ± 0.01 |
| Inverse gamma tails | 95.41 ± 0.07 | 28.03 ± 0.03 | 76.38 ± 0.04 |
| Inverse gamma lower inverse | 697.61 ± 0.31 | 165.01 ± 0.08 | 180.60 ± 0.20 |
| Inverse gamma upper inverse | 696.25 ± 0.27 | 164.10 ± 0.27 | 178.31 ± 0.20 |
| Inverse Gaussian density | 20.97 ± 0.01 | 2.17 ± 0.01 | 4.54 ± 0.01 |
| Inverse Gaussian tails | 86.56 ± 0.06 | 14.38 ± 0.01 | 71.85 ± 0.03 |
| Inverse Gaussian lower inverse | 815.10 ± 0.20 | 134.16 ± 0.04 | 729.87 ± 0.51 |
| Inverse Gaussian upper inverse | 815.13 ± 0.24 | 134.41 ± 0.07 | 1082.97 ± 0.44 |
| Mixture density | 27.82 ± 0.03 | 2.34 ± 0.01 | 22.29 ± 0.12 |
| Mixture tails | 33.12 ± 0.01 | 5.06 ± 0.01 | 56.49 ± 0.04 |
| Mixture lower inverse | 445.56 ± 0.18 | 64.03 ± 0.03 | 504.34 ± 2.01 |
| Mixture upper inverse | 445.62 ± 0.09 | 63.91 ± 0.03 | 439.78 ± 3.33 |
| Angular density | 15.10 ± 0.01 | 6.59 ± 0.01 | 17.43 ± 0.09 |
| Angular tails | 104.85 ± 0.05 | 106.06 ± 0.05 | 871.82 ± 4.89 |
| Angular lower inverse | 737.43 ± 0.33 | 741.46 ± 0.56 | 1950.53 ± 1.95 |
| Angular upper inverse | 737.62 ± 0.64 | 741.30 ± 0.58 | 1950.75 ± 3.26 |

The initial 63-step inverse Gaussian lower solve at width eight
took 6,047 µs. A Gaussian seed and safeguarded Newton steps reduced
it to 614 µs. Evaluating the normal ratios in parallel reduced it
to 134 µs. The same mixture query fell from 548 to 64 µs. The
circular integral uses SIMD across quadrature nodes and adds in
node order. Wider batches have little effect there. At n = 13
the angular lower inverse took 9.28 µs for width one and 11.12 µs
for width eight. Construction is excluded. The final benchmark text
measured 520,830 bytes.

## Integration

Eight source tasks took 6.0 seconds with four workers. Eight
package clients took 5.6 seconds with five workers. The package
measured 5,332,532 bytes. Formatting left 1,362 files unchanged.
The lock stayed unchanged. Invalid-width probes rejected zero at
the standard library and 16 and 32 at the shared distribution check.

All 790 tasks passed in 309.1 seconds with seven workers. The
396 test runners reported 1,956 passing cases and three successful
standalone runners. All 394 examples passed. The four generic x86-64
runners passed 14 cases. All nine targets compiled for generic
AArch64 without execution. Link checks covered 600 relative links.
