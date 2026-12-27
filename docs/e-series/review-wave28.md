# E109–E112 · Distributions on the real line

[Formulas and limits](../location-distributions.md) · [Reference procedure](../references.md#location-and-scale-panels) · [Driver](../../benchmarks/location_distributions.mojo)

## Checking both tails

The pinned standard library provides the angular, exponential, error
and logarithm functions. These laws share checked batch evaluation,
normal probabilities, Owen quadrature and gradual underflow handling.
Native checks cover reflection, standardization, central and remote
probabilities, independent density integrals, normal and squared-normal
limits, both inverses and invalid or partly filled batches.

For 8,224 rows and four widths, all 164,480 results met the preset
limits against 113-bit Boost. Use 2e−11 times the reference magnitude
plus eight minimum subnormals. For inverses use the greater of scale
and reference magnitude. Infinite signs must agree. Widths agreed
exactly. The largest observed error used one eighth of the budget.
These measurements do not establish a general error bound.

At width one the default double comparison missed the thresholds on
128 of 41,120 results. For example, a Cauchy density with scale
1e−120 at 5.843091393593659e34 returned zero in double. The
higher-precision result was 9.323195018804812e−191. Independent
long-double integration and bisection also agreed within tolerance
on all 2,056 skew rows at all widths.

An early skew tail calculation lost up to 16 minimum subnormals
on three rows by scaling an already tiny intermediate. Multiplying
the geometric factors first fixed it. A second sweep used 121
probabilities at each of 24 positive shapes from 1e−300 through
`Float64.max_finite`. At shape 1e308 and probability 2⁻¹⁰²⁴ a Newton
step rounded to zero too soon. Keeping subnormal steps restored
the inverse round trip. The same sweep then passed in both tails.

## AMD timing

Use the [shared driver](../../benchmarks/law_timing.mojo), a pinned
logical CPU on the Threadripper PRO 9955WX, Mojo 1.3.0 (`421b1046`)
with `--fp-mode contract=off` and g++ 13.3 C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Use groups 0, 1, 3,
7 and lengths 13, 67, 1,027, rotate widths, take two warmups and seven
samples in each of three processes with `max(2,512//n)` batches per
measurement. The final round checked 16,128 Mojo and 4,032 Boost
checksums. Medians ± MAD below are µs per group 0 batch of 1,027,
including output allocation and consumption.

| Query | Width 1 | Width 8 | Boost double |
|---|---:|---:|---:|
| Logistic density | 10.04 ± 0.01 | 1.35 ± 0.01 | 5.04 ± 0.01 |
| Logistic lower inverse | 12.90 ± 0.01 | 2.99 ± 0.01 | 7.60 ± 0.01 |
| Laplace tails | 9.81 ± 0.01 | 1.85 ± 0.01 | 6.81 ± 0.02 |
| Laplace upper inverse | 7.34 ± 0.01 | 1.30 ± 0.01 | 4.24 ± 0.04 |
| Cauchy tails | 13.18 ± 0.01 | 2.47 ± 0.01 | 18.12 ± 0.03 |
| Cauchy lower inverse | 30.97 ± 0.01 | 3.44 ± 0.01 | 8.15 ± 0.04 |
| Skew normal density | 34.30 ± 0.03 | 4.40 ± 0.01 | 24.87 ± 0.04 |
| Skew normal tails | 195.00 ± 0.27 | 44.95 ± 0.03 | 2,147.41 ± 0.71 |
| Skew normal lower inverse | 1,999.00 ± 0.35 | 400.05 ± 0.18 | 2,631.08 ± 0.83 |
| Skew normal upper inverse | 1,998.51 ± 0.21 | 399.23 ± 0.20 | 796.87 ± 0.47 |

The ordinary skew density now uses `erfc` and reserves the log path
for remote inputs. This reduced the width-one median from
85.18 ± 0.03 µs. Scalar inverse performance depends on the query and
shape. The results here concern one CPU and these fixtures.

## Review of E097–E112

The elliptic functions share Carlson forms. The next three groups
added twelve continuous laws behind one checked interface. Keep the
common batch, validation and tail plumbing there. Individual laws
choose their own density limits and inversion algorithms. The skew
inverse uses the existing 32-point Gauss table and one factored
Owen integrand. A general solver would need several policies for
coordinate changes, stopping and lane bounds. Keep those local until
another law requires the same choices.

The package grew from 4,989,391 bytes after E096 to 5,131,331 bytes
after E112. The final driver text was 279,532 bytes. The eight new
programs compiled and ran from source in 5.2 seconds with four
workers. Adding the Owen tests and example gave ten package clients
in 6.3 seconds with five workers. The lock stayed unchanged and
formatting left 1,301 files unchanged. Compile probes rejected zero
width in stdlib and widths 16 and 32 at the shared constraint.

On AMD all 376 test runners and 374 examples passed, with 1,896
cases in 373 summaries and three assertion programs. Generic x86-64
ran all 16 focused tests. The ten clients and benchmark compiled for
generic Linux AArch64. Intel and ARM execution are pending.
