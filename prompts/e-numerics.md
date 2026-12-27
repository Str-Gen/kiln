# Kiln E233–E264 · Blue1 roadmap

The [previous queue](e-extensions.md) ends at E232. The
[implementation index](../docs/roadmap.md) links to the evidence.
The entries below are planned operations. None contributes to the
[family counts](../README.md#boost-and-kiln-at-a-glance) until it ships.

## Why these operations

The December 27, 2026 review compared local Boost headers with the
public package through E232 and F204 and the pinned Mojo standard
library. The [inspected tree](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
selects the revisions linked below under the
[Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).

1. Start with reusable operations on [compressed rows](../docs/sparse-matrix.md).
   A sparse vector should support a wide dimension without dense storage.
2. Build diagnostics that later comparisons can share. Include direct
   comparisons with the pinned standard library wherever semantics overlap.
3. Reuse BigInt, interpolation, distribution and integration interfaces.
   Compare random sampling laws separately from exact word consumption.
4. Finish the elliptic group after the [existing real kernels](../docs/elliptic-integrals.md).
   State the accepted domain, branch and argument order at each boundary.

Follow the [E acceptance checks](e-series.md#acceptance) and
[shared agreement](shared.md). Start each row with a public example
and a failing native test. Use named tasks while iterating. Set error
budgets before comparing numerical results. Check the frozen package
after each group of four. Inspect local Boost again after E264.

## Wave 59 · Sparse vectors

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E233 | Build a real compressed vector from index and value pairs. | Compare with a one-row CSR matrix. Check unsorted duplicates, exact cancellations and a huge empty dimension. | [vector_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/vector_sparse.hpp) |
| E234 | Add two scaled compressed vectors by merging indices. | Use a dense model and verify sorted nonzeros, aliasing, zero coefficients and unequal sizes. | [vector_expression](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/vector_expression.hpp) |
| E235 | Compute an inner product by intersecting sorted supports. | Check disjoint and nested supports, unequal lengths, overflow and the documented summation order. | [vector_expression](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/vector_expression.hpp) |
| E236 | Produce the sparse outer product in compressed row order. | Check every cell on small inputs, zero rows, output byte limits and construction work per stored pair. | [matrix_expression](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_expression.hpp) |

## Wave 60 · Floating-point steps

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E237 | Move by a signed number of representable values. | Compare small steps with repeated nextafter. Cover signed zero, subnormals, exponent transitions and the largest finite values. | [special_functions/next](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/next.hpp) |
| E238 | Count the signed distance between finite binary64 values. | Test antisymmetry and round trips. Use a wide integer count and spell out where the Boost result rounds. | [special_functions/next](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/next.hpp) |
| E239 | Report the spacing for a given magnitude. | Derive expected powers of two independently. Include zero, both sides of each binade and maximum finite input. | [special_functions/ulp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ulp.hpp) |
| E240 | Compare values in relative and machine epsilon units. | Check symmetry, zero and opposite signs. Specify saturation and nonfinite policies before comparison. | [special_functions/relative_difference](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/relative_difference.hpp) |

## Wave 61 · Conditioning and convergence

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E241 | Accumulate the condition number of a sum. | Check against exact small sums and absolute sums. Include all zeros, exact cancellation and merging. | [tools/condition_numbers](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/condition_numbers.hpp) |
| E242 | Estimate the local relative condition number of a function. | Check powers against analytic derivatives and compare the existing finite difference and jet paths. Bound evaluations. | [tools/condition_numbers](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/condition_numbers.hpp) |
| E243 | Compute the arithmetic-geometric mean of nonnegative inputs. | Exercise symmetry, homogeneity, extreme ratios and zero. Check the complete elliptic integral identity. | [tools/agm](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/agm.hpp) |
| E244 | Expand finite inputs using centered continued fractions. | Compare rational reconstructions and signed partial quotients. Check tie handling, truncation and the iteration cap. | [tools/centered_continued_fraction](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/centered_continued_fraction.hpp) |

## Wave 62 · Exact counting

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E245 | Generate factorial and double factorial values using BigInt. | Check recurrence and parity over exact integers. Compare through the representable range of the pinned reference. | [special_functions/factorials](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/factorials.hpp) |
| E246 | Form rising and falling products of integer arguments. | Compare explicit products for both signs, zero factors and order zero. State the accepted order domain. | [special_functions/factorials](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/factorials.hpp) |
| E247 | Compute exact binomial coefficients without a factorial table. | Test Pascal recurrence, symmetry, invalid indices and divisibility at every step. | [special_functions/binomial](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/binomial.hpp) |
| E248 | Evaluate indexed Fibonacci numbers and consecutive pairs. | Compare with addition on short prefixes and doubling identities on longer ones. Bound result storage. | [special_functions/fibonacci](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/fibonacci.hpp) |

## Wave 63 · Uniform splines and vector curves

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E249 | Evaluate a centered cardinal B-spline and its derivatives. | Check compact support, symmetry and partition of unity. Specify knot behavior at low degrees. | [special_functions/cardinal_b_spline](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/cardinal_b_spline.hpp) |
| E250 | Interpolate uniformly sampled data with a quadratic spline. | Check every knot, endpoint slope policies, minimal lengths and interior quadratic fixtures. | [interpolators/cardinal_quadratic_b_spline](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cardinal_quadratic_b_spline.hpp) |
| E251 | Interpolate uniform samples with a quintic spline and two derivatives. | Check polynomial reproduction with supplied endpoint data and compare interior derivatives independently. | [interpolators/cardinal_quintic_b_spline](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cardinal_quintic_b_spline.hpp) |
| E252 | Evaluate multiple coordinates using shared barycentric weights. | Compare with one scalar interpolator per coordinate at and between nodes. Check tangents, shape errors and lifetimes. | [interpolators/vector_barycentric_rational](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/vector_barycentric_rational.hpp) |

## Wave 64 · Sampling from existing laws

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E253 | Sample a Laplace law with explicit location and scale. | Compare a fixed uniform grid with the existing CDF. Check center symmetry, endpoint handling and scale errors. | [laplace_distribution](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/laplace_distribution.hpp) |
| E254 | Sample a Cauchy law from a supplied engine. | Use quantiles and median checks instead of sample moments. Exercise the extreme finite unit inputs. | [cauchy_distribution](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/cauchy_distribution.hpp) |
| E255 | Transform a standard normal draw to a lognormal sample. | Check the log transform, exponent limits, state consumption and location versus distribution mean. | [lognormal_distribution](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/lognormal_distribution.hpp) |
| E256 | Choose a phase and draw its exponential waiting time. | Check deterministic phase boundaries, zero weights, rate validation and survival probabilities of the mixture. | [hyperexponential_distribution](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/hyperexponential_distribution.hpp) |

## Wave 65 · Alternative expansions and quadrature

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E257 | Expand positive inputs into Engel digits with a finite budget. | Reconstruct rational fixtures by exact arithmetic. Check terminators, digit growth and exhaustion. | [tools/engel_expansion](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/engel_expansion.hpp) |
| E258 | Generate Lüroth digits and reconstruct finite prefixes. | Use exact cylinder endpoints and document the choice of expansion at a boundary. | [tools/luroth_expansion](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/luroth_expansion.hpp) |
| E259 | Integrate a bounded two-variable function over the unit square. | Compare constants and separable monomials with exact integrals. Record cubature level, work and error estimates. | [quadrature/van_den_bos_unit_square](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/van_den_bos_unit_square.hpp) |
| E260 | Estimate a box integral from an injected deterministic stream. | Check a hand-replayed sequence, callback counts and reported uncertainty. Compare statistical error across fixed seeds. | [quadrature/naive_monte_carlo](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/naive_monte_carlo.hpp) |

## Wave 66 · Elliptic complements

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E261 | Add Carlson’s symmetric integral of the second kind. | Check permutation symmetry, repeated arguments, homogeneity and limits on the domain boundary. | [special_functions/ellint_rg](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rg.hpp) |
| E262 | Evaluate the complete and incomplete elliptic D integral. | Compare with quadrature and the first and second kinds outside cancellation zones. Handle zero modulus independently. | [special_functions/ellint_d](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_d.hpp) |
| E263 | Compute Jacobi zeta as a function of modulus and angle. | Cross-check an integral definition, oddness, endpoint values and small angles. | [special_functions/jacobi_zeta](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/jacobi_zeta.hpp) |
| E264 | Compute Heuman’s lambda for a stated real domain. | Compare the complementary-integral identity, endpoint limits and reduction outside the principal interval. | [special_functions/heuman_lambda](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/heuman_lambda.hpp) |
