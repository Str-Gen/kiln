# Kiln blue1 • E001–E144

Build 144 new native Mojo capabilities in 36 groups of four. Start with reusable integer and geometry policies, then move through reproducible sampling, numerical algorithms and statistical models. Treat the [Boost snapshot](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c) as an external reference. Each link pins a module revision. The header identifies a design or comparison target. Verify the exact operation, domain and policy before claiming parity.

## Acceptance

- Audit the merged baseline, D-series, C109–C128 plans and pinned stdlib. Reuse shared pieces. A previously shipped operation, thin wrapper, type alias or width variant earns no ID. Replace any overlap with a distinct documented Boost operation and retain 144 net additions.
- For every ID specify inputs, ownership, failure semantics, complexity and invalidation. Begin with a runnable example and failing native tests. Supply an independent model, adversarial fixtures, and a matched Boost comparison where semantics coincide. Record gaps explicitly. Do not copy upstream sources into Kiln.
- Use small traits for genuine policies such as scalar arithmetic, vector access, generator state, termination and distributions. Exercise more than one conforming type, including a user-defined implementation. Specialize dimensions, bounds and widths at compile time where useful. Test rejected shapes and invalid policy combinations separately from passing builds.
- Keep one source tree for Apple arm64 and AMD x86-64. No architecture forks, C++ runtime, FFI or Python in library, tests, examples or maintained benchmarks. Compare scalar and SIMD with width one, native width, odd tails and subspans. Require measured benefit before claiming speedups. Keep a portable scalar path.
- Require identical discrete outputs where algorithms and seeds match. Define absolute, relative or ULP budgets before running floating-point panels. Check nonfinite inputs, underflow, cancellation and convergence failures. Never loosen tolerance solely to pass a host. For samplers use deterministic transforms plus fixed-seed statistical panels with predeclared thresholds.
- Each distribution target includes checked parameters, density or mass, CDF, direct survivor function and quantiles with explicit endpoint policies. Generator targets implement sampling with an injectable engine and explicit reproducibility semantics.
- Every wave closes with four reviewed implementations, both native builds, full suites, examples, separate package consumers and applicable benchmark drivers. Distinguish pending hardware checks from passes. Preserve raw evidence per ID and architecture. Reassess reuse, public API and compile cost every four waves.

## Wave 1 · Integer policies

Check signed minima, overflow and exhaustive small pairs.

| ID | Deliverable | Boost reference |
|---|---|---|
| E001 | Extended-range gcd and checked lcm | [integer/common_factor.hpp](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/common_factor.hpp) |
| E002 | Bézout certificates | [integer/extended_euclidean.hpp](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/extended_euclidean.hpp) |
| E003 | Checked integer log₂ and power-of-two bounds | [integer/integer_log2.hpp](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/integer_log2.hpp) |
| E004 | Compile-time bit field masks | [integer/integer_mask.hpp](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/integer_mask.hpp) |

## Wave 2 · Typed vectors

Check dimension errors at compile time and scalar coordinate fixtures.

| ID | Deliverable | Boost reference |
|---|---|---|
| E005 | Adapt borrowed fixed arrays | [qvm/vec_traits.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/vec_traits.hpp) |
| E006 | Alias-safe component permutations | [qvm/swizzle.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/swizzle.hpp) |
| E007 | Signed 3D cross product | [qvm/vec_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/vec_operations.hpp) |
| E008 | Row and column vector transforms | [qvm/vec_mat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/vec_mat_operations.hpp) |

## Wave 3 · Fixed matrices

Compare against explicit entries, minors and singular fixtures.

| ID | Deliverable | Boost reference |
|---|---|---|
| E009 | Strided fixed matrix adapters | [qvm/mat_traits.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/mat_traits.hpp) |
| E010 | Writable row and column deletion views | [qvm/map_mat_mat.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/map_mat_mat.hpp) |
| E011 | Small fixed determinant | [qvm/mat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/mat_operations.hpp) |
| E012 | Checked small inverse | [qvm/mat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/mat_operations.hpp) |

E010 substitutes Boost.QVM row/column deletion mapping for the original writable
submatrix and transpose assignment. The existing MatrixView already provides
writable slice and transpose operations. Deleting an interior coordinate
adds a non-affine mapping capability.

## Wave 4 · Rotations

Check basis action, composition order and q versus −q.

| ID | Deliverable | Boost reference |
|---|---|---|
| E013 | Hamilton products and inverses | [qvm/quat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/quat_operations.hpp) |
| E014 | Axis-angle rotations | [qvm/quat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/quat_operations.hpp) |
| E015 | Rotate 3D vectors | [qvm/quat_vec_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/quat_vec_operations.hpp) |
| E016 | Short-arc spherical interpolation | [qvm/quat_operations.hpp](https://github.com/boostorg/qvm/blob/2e574dd16f812b99423ad20fa72b3738ff053390/include/boost/qvm/quat_operations.hpp) |

## Wave 5 · Engine state

Match golden streams after seeding, copying and skipping.

| ID | Deliverable | Boost reference |
|---|---|---|
| E017 | Parameterized congruential engine | [random/linear_congruential.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/linear_congruential.hpp) |
| E018 | MT19937 recurrence | [random/mersenne_twister.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/mersenne_twister.hpp) |
| E019 | Lagged Fibonacci engine | [random/lagged_fibonacci.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/lagged_fibonacci.hpp) |
| E020 | Subtract-with-carry engine | [random/subtract_with_carry.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/subtract_with_carry.hpp) |

## Wave 6 · Stream adapters

Compare a hand-stepped source, draw counts and block edges.

| ID | Deliverable | Boost reference |
|---|---|---|
| E021 | Luxury block decimation | [random/discard_block.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/discard_block.hpp) |
| E022 | Unbiased bit packing | [random/independent_bits.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/independent_bits.hpp) |
| E023 | Shuffle table engine | [random/shuffle_order.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/shuffle_order.hpp) |
| E024 | Shifted engine composition | [random/xor_combine.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/xor_combine.hpp) |

## Wave 7 · Sequence design

Check published prefixes, dimension boundaries and restart equivalence.

| ID | Deliverable | Boost reference |
|---|---|---|
| E025 | Seed material expansion | [random/seed_seq.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/seed_seq.hpp) |
| E026 | Sobol points | [random/sobol.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/sobol.hpp) |
| E027 | Faure points | [random/faure.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/faure.hpp) |
| E028 | Niederreiter base-two points | [random/niederreiter_base2.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/niederreiter_base2.hpp) |

## Wave 8 · Weighted sampling

Integrate exact masses, verify zero weights and fixed-seed frequencies.

E029 replaces the original categorical weighted sampler because Kiln already
ships `AliasSampler` with exact integer mass and caller-injected column/ticket
draws. Triangular continuous sampling is a distinct Boost.Random capability.

| ID | Deliverable | Boost reference |
|---|---|---|
| E029 | Triangular continuous sampler | [random/triangle_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/triangle_distribution.hpp) |
| E030 | Piecewise constant sampler | [random/piecewise_constant_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/piecewise_constant_distribution.hpp) |
| E031 | Piecewise linear sampler | [random/piecewise_linear_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/piecewise_linear_distribution.hpp) |
| E032 | Isotropic sphere sampler | [random/uniform_on_sphere.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/uniform_on_sphere.hpp) |

## Wave 9 · Polynomials

Check exact small coefficients and reconstruct operands.

| ID | Deliverable | Boost reference |
|---|---|---|
| E033 | Owned coefficient arithmetic and normalization | [math/tools/polynomial.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/polynomial.hpp) |
| E034 | Quotient and remainder | [math/tools/polynomial.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/polynomial.hpp) |
| E035 | Polynomial gcd over a declared domain | [math/tools/polynomial_gcd.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/polynomial_gcd.hpp) |
| E036 | Blocked polynomial evaluation | [math/tools/estrin.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/estrin.hpp) |

## Wave 10 · Root finding

Use factored fixtures, residual bounds and repeated roots.

| ID | Deliverable | Boost reference |
|---|---|---|
| E037 | Bracketed TOMS 748 solver | [math/tools/toms748_solve.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/toms748_solve.hpp) |
| E038 | Safeguarded derivative root solver | [math/tools/roots.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/roots.hpp) |
| E039 | All real cubic roots | [math/tools/cubic_roots.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/cubic_roots.hpp) |
| E040 | All real quartic roots | [math/tools/quartic_roots.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/quartic_roots.hpp) |

## Wave 11 · Series and fractions

Compare finite truncations with rational models and enforce budgets.

| ID | Deliverable | Boost reference |
|---|---|---|
| E041 | Generalized continued fraction evaluation | [math/tools/fraction.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/fraction.hpp) |
| E042 | Simple convergents | [math/tools/simple_continued_fraction.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/simple_continued_fraction.hpp) |
| E043 | Adaptive summation with error status | [math/tools/series.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/series.hpp) |
| E044 | Alternating series acceleration | [math/tools/cohen_acceleration.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/cohen_acceleration.hpp) |

## Wave 12 · Derivative policies

Check analytic derivatives, shared subexpressions and endpoint behavior.

| ID | Deliverable | Boost reference |
|---|---|---|
| E045 | Forward Taylor jets | [math/differentiation/autodiff.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/autodiff.hpp) |
| E046 | Reverse gradient tape | [math/differentiation/autodiff_reverse.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/autodiff_reverse.hpp) |
| E047 | High-order adaptive differentiation with error estimates | [math/differentiation/finite_difference.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/finite_difference.hpp) |
| E048 | Noisy derivative filters | [math/differentiation/lanczos_smoothing.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/differentiation/lanczos_smoothing.hpp) |

## Wave 13 · Shape control

Check knots, monotonic runs, overshoot fixtures and derivatives.

| ID | Deliverable | Boost reference |
|---|---|---|
| E049 | Monotone cubic interpolation | [math/interpolators/pchip.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/pchip.hpp) |
| E050 | Modified Akima interpolation | [math/interpolators/makima.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/makima.hpp) |
| E051 | Value and two derivatives per knot | [math/interpolators/quintic_hermite.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/quintic_hermite.hpp) |
| E052 | Value and three derivatives per knot | [math/interpolators/septic_hermite.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/septic_hermite.hpp) |

## Wave 14 · Parametric curves

Check endpoints, affine transformations and exact sampled waves.

| ID | Deliverable | Boost reference |
|---|---|---|
| E053 | Bézier evaluation and tangent | [math/interpolators/bezier_polynomial.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/bezier_polynomial.hpp) |
| E054 | Centripetal Catmull–Rom paths | [math/interpolators/catmull_rom.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/catmull_rom.hpp) |
| E055 | Periodic trigonometric interpolation | [math/interpolators/cardinal_trigonometric.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/cardinal_trigonometric.hpp) |
| E056 | Bandlimited sample reconstruction | [math/interpolators/whittaker_shannon.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/interpolators/whittaker_shannon.hpp) |

## Wave 15 · Integration

Check analytic moments, truncation diagnostics and work limits.

| ID | Deliverable | Boost reference |
|---|---|---|
| E057 | Adaptive embedded quadrature | [math/quadrature/gauss_kronrod.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/gauss_kronrod.hpp) |
| E058 | Gaussian-weighted quadrature | [math/quadrature/gauss_hermite.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/gauss_hermite.hpp) |
| E059 | Whole-line integration | [math/quadrature/sinh_sinh.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/sinh_sinh.hpp) |
| E060 | Oscillatory half-line integrals | [math/quadrature/ooura_fourier_integrals.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/quadrature/ooura_fourier_integrals.hpp) |

## Wave 16 · Inference

Use tiny hand tables, tied samples and degenerate nulls.

| ID | Deliverable | Boost reference |
|---|---|---|
| E061 | One- and two-sample Student tests | [math/statistics/t_test.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/t_test.hpp) |
| E062 | Known-variance mean tests | [math/statistics/z_test.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/z_test.hpp) |
| E063 | Randomness runs test | [math/statistics/runs_test.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/runs_test.hpp) |
| E064 | Portmanteau autocorrelation test | [math/statistics/ljung_box.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/ljung_box.hpp) |

## Wave 17 · Model checks

Use permutation enumeration, exact fits and shifted data.

| ID | Deliverable | Boost reference |
|---|---|---|
| E065 | Least squares with intercept and fit score | [math/statistics/linear_regression.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/linear_regression.hpp) |
| E066 | Directional rank dependence | [math/statistics/chatterjee_correlation.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/chatterjee_correlation.hpp) |
| E067 | Normality statistic | [math/statistics/anderson_darling.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/anderson_darling.hpp) |
| E068 | Signal-to-noise and crest metrics | [math/statistics/signal_statistics.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/signal_statistics.hpp) |

## Wave 18 · Gamma family

Check recurrences, poles and logarithmic scaling.

| ID | Deliverable | Boost reference |
|---|---|---|
| E069 | Signed log gamma and gamma ratios | [math/special_functions/gamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/gamma.hpp) |
| E070 | Digamma reflection and recurrence | [math/special_functions/digamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/digamma.hpp) |
| E071 | Trigamma evaluation | [math/special_functions/trigamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/trigamma.hpp) |
| E072 | Higher polygamma orders | [math/special_functions/polygamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/polygamma.hpp) |

## Wave 19 · Probability kernels

Check complementary tails independently and inverse round trips.

| ID | Deliverable | Boost reference |
|---|---|---|
| E073 | Regularized incomplete gamma and inverse | [math/special_functions/gamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/gamma.hpp) |
| E074 | Regularized incomplete beta and inverse | [math/special_functions/beta.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/beta.hpp) |
| E075 | Inverse error and complementary error functions | [math/special_functions/erf.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/erf.hpp) |
| E076 | Owen’s T integral | [math/special_functions/owens_t.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/owens_t.hpp) |

## Wave 20 · Transcendentals

Check defining equations, branch cuts and removable singularities.

| ID | Deliverable | Boost reference |
|---|---|---|
| E077 | Both real Lambert W branches | [math/special_functions/lambert_w.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/lambert_w.hpp) |
| E078 | Exponential integrals | [math/special_functions/expint.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/expint.hpp) |
| E079 | Real Riemann zeta | [math/special_functions/zeta.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/zeta.hpp) |
| E080 | Normalized cardinal sine and small argument series | [math/special_functions/sinc.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/sinc.hpp) |

## Wave 21 · Orthogonal bases

Check degree-zero anchors, recurrence and weighted orthogonality.

| ID | Deliverable | Boost reference |
|---|---|---|
| E081 | Associated Legendre functions | [math/special_functions/legendre.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/legendre.hpp) |
| E082 | Generalized Laguerre polynomials | [math/special_functions/laguerre.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/laguerre.hpp) |
| E083 | Hermite polynomials | [math/special_functions/hermite.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/hermite.hpp) |
| E084 | Gegenbauer polynomials | [math/special_functions/gegenbauer.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/gegenbauer.hpp) |

## Wave 22 · Spectral tools

Check symmetry, reconstruction and basis impulses.

| ID | Deliverable | Boost reference |
|---|---|---|
| E085 | Chebyshev series and Clenshaw evaluation | [math/special_functions/chebyshev.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/chebyshev.hpp) |
| E086 | Function-to-series approximation | [math/special_functions/chebyshev_transform.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/chebyshev_transform.hpp) |
| E087 | Jacobi polynomials | [math/special_functions/jacobi.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/jacobi.hpp) |
| E088 | Complex spherical harmonics | [math/special_functions/spherical_harmonic.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/spherical_harmonic.hpp) |

## Wave 23 · Wave functions

Check Wronskians, derivative identities and small arguments.

| ID | Deliverable | Boost reference |
|---|---|---|
| E089 | Cylindrical Bessel J and Y | [math/special_functions/bessel.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/bessel.hpp) |
| E090 | Modified Bessel I and K | [math/special_functions/bessel.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/bessel.hpp) |
| E091 | Bessel derivatives | [math/special_functions/bessel_prime.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/bessel_prime.hpp) |
| E092 | Airy functions and derivatives | [math/special_functions/airy.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/airy.hpp) |

## Wave 24 · Symmetric integrals

Check permutations, homogeneity and equal arguments.

| ID | Deliverable | Boost reference |
|---|---|---|
| E093 | Carlson RC | [math/special_functions/ellint_rc.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rc.hpp) |
| E094 | Carlson RF | [math/special_functions/ellint_rf.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rf.hpp) |
| E095 | Carlson RD | [math/special_functions/ellint_rd.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rd.hpp) |
| E096 | Carlson RJ | [math/special_functions/ellint_rj.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_rj.hpp) |

## Wave 25 · Elliptic functions

Compare defining integrals, period reduction and limiting moduli.

| ID | Deliverable | Boost reference |
|---|---|---|
| E097 | First-kind elliptic integral | [math/special_functions/ellint_1.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_1.hpp) |
| E098 | Second-kind elliptic integral | [math/special_functions/ellint_2.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_2.hpp) |
| E099 | Third-kind elliptic integral | [math/special_functions/ellint_3.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/ellint_3.hpp) |
| E100 | Jacobi sn, cn and dn | [math/special_functions/jacobi_elliptic.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/jacobi_elliptic.hpp) |

## Wave 26 · Positive continuous laws

Check scale equivariance, zero support and tail quantiles.

| ID | Deliverable | Boost reference |
|---|---|---|
| E101 | exponential distribution | [math/distributions/exponential.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/exponential.hpp) |
| E102 | gamma distribution | [math/distributions/gamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/gamma.hpp) |
| E103 | weibull distribution | [math/distributions/weibull.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/weibull.hpp) |
| E104 | lognormal distribution | [math/distributions/lognormal.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/lognormal.hpp) |

## Wave 27 · Bounded laws

Check endpoints, normalization and one-sided limits.

| ID | Deliverable | Boost reference |
|---|---|---|
| E105 | uniform distribution | [math/distributions/uniform.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/uniform.hpp) |
| E106 | triangular distribution | [math/distributions/triangular.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/triangular.hpp) |
| E107 | arcsine distribution | [math/distributions/arcsine.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/arcsine.hpp) |
| E108 | beta distribution | [math/distributions/beta.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/beta.hpp) |

## Wave 28 · Location and scale

Check symmetry where applicable and extreme probabilities.

| ID | Deliverable | Boost reference |
|---|---|---|
| E109 | logistic distribution | [math/distributions/logistic.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/logistic.hpp) |
| E110 | laplace distribution | [math/distributions/laplace.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/laplace.hpp) |
| E111 | cauchy distribution | [math/distributions/cauchy.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/cauchy.hpp) |
| E112 | skew normal distribution | [math/distributions/skew_normal.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/skew_normal.hpp) |

## Wave 29 · Classical inference laws

Check degree-of-freedom limits and independent probability identities.

| ID | Deliverable | Boost reference |
|---|---|---|
| E113 | chi squared distribution | [math/distributions/chi_squared.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/chi_squared.hpp) |
| E114 | students t distribution | [math/distributions/students_t.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/students_t.hpp) |
| E115 | fisher f distribution | [math/distributions/fisher_f.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/fisher_f.hpp) |
| E116 | inverse chi squared distribution | [math/distributions/inverse_chi_squared.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/inverse_chi_squared.hpp) |

## Wave 30 · Count laws

Enumerate small supports and test discrete quantile inequalities.

| ID | Deliverable | Boost reference |
|---|---|---|
| E117 | bernoulli distribution | [math/distributions/bernoulli.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/bernoulli.hpp) |
| E118 | geometric distribution | [math/distributions/geometric.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/geometric.hpp) |
| E119 | negative binomial distribution | [math/distributions/negative_binomial.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/negative_binomial.hpp) |
| E120 | hypergeometric distribution | [math/distributions/hypergeometric.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/hypergeometric.hpp) |

## Wave 31 · Extreme and radial laws

Check support transitions, scale changes and survivor tails.

| ID | Deliverable | Boost reference |
|---|---|---|
| E121 | pareto distribution | [math/distributions/pareto.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/pareto.hpp) |
| E122 | rayleigh distribution | [math/distributions/rayleigh.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/rayleigh.hpp) |
| E123 | extreme value distribution | [math/distributions/extreme_value.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/extreme_value.hpp) |
| E124 | generalized extreme value distribution | [math/distributions/generalized_extreme_value.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/generalized_extreme_value.hpp) |

## Wave 32 · Noncentral laws

Check zero noncentrality and independent mixture or integral models.

| ID | Deliverable | Boost reference |
|---|---|---|
| E125 | non central beta distribution | [math/distributions/non_central_beta.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/non_central_beta.hpp) |
| E126 | non central chi squared distribution | [math/distributions/non_central_chi_squared.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/non_central_chi_squared.hpp) |
| E127 | non central f distribution | [math/distributions/non_central_f.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/non_central_f.hpp) |
| E128 | non central t distribution | [math/distributions/non_central_t.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/non_central_t.hpp) |

## Wave 33 · Specialized laws

Check moments where finite, normalization and endpoint limits.

| ID | Deliverable | Boost reference |
|---|---|---|
| E129 | inverse gamma distribution | [math/distributions/inverse_gamma.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/inverse_gamma.hpp) |
| E130 | inverse gaussian distribution | [math/distributions/inverse_gaussian.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/inverse_gaussian.hpp) |
| E131 | hyperexponential distribution | [math/distributions/hyperexponential.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/hyperexponential.hpp) |
| E132 | von mises distribution | [math/distributions/von_mises.hpp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/distributions/von_mises.hpp) |

## Wave 34 · Count generation

Check empirical mass, tails and extreme legal parameters.

| ID | Deliverable | Boost reference |
|---|---|---|
| E133 | binomial distribution sampler | [random/binomial_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/binomial_distribution.hpp) |
| E134 | negative binomial distribution sampler | [random/negative_binomial_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/negative_binomial_distribution.hpp) |
| E135 | geometric distribution sampler | [random/geometric_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/geometric_distribution.hpp) |
| E136 | poisson distribution sampler | [random/poisson_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/poisson_distribution.hpp) |

## Wave 35 · Continuous generation

Check quantile bins and analytic moments with predetermined tolerances.

| ID | Deliverable | Boost reference |
|---|---|---|
| E137 | gamma distribution sampler | [random/gamma_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/gamma_distribution.hpp) |
| E138 | beta distribution sampler | [random/beta_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/beta_distribution.hpp) |
| E139 | chi squared distribution sampler | [random/chi_squared_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/chi_squared_distribution.hpp) |
| E140 | fisher f distribution sampler | [random/fisher_f_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/fisher_f_distribution.hpp) |

## Wave 36 · Tail generation

Check fixed-seed quantile bins, endpoints and invalid parameters.

| ID | Deliverable | Boost reference |
|---|---|---|
| E141 | student t distribution sampler | [random/student_t_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/student_t_distribution.hpp) |
| E142 | weibull distribution sampler | [random/weibull_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/weibull_distribution.hpp) |
| E143 | inverse gaussian distribution sampler | [random/inverse_gaussian_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/inverse_gaussian_distribution.hpp) |
| E144 | extreme value distribution sampler | [random/extreme_value_distribution.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/extreme_value_distribution.hpp) |
