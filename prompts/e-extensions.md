# Kiln E193–E232 · Blue1 roadmap

The [previous queue](e-next.md) reached E192. The
[implementation index](../docs/roadmap.md) links to the completed
groups. These rows are plans until accompanied by a review.

## Priorities

The December 27, 2026 review compared local Boost headers, public
operations through E192 and F164, and the pinned Mojo standard
library. It used the [inspected tree](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
and the [Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt).

1. Build on existing single-stream P², running moments and histogram
   operations. Prioritize bounded summaries and clearly distinguish
   approximation, rank semantics, weighting and merge support.
2. Extend signal statistics and stable elementary transforms.
   Check the pinned arithmetic primitives directly when they overlap.
3. Reuse RandomWordEngine for deterministic simulation. Keep
   sequence compatibility separate from sampling quality.
4. Supplement L-BFGS and differential evolution with a bounded
   scalar minimizer and alternative update rules. Preserve objective
   lifetimes, budgets and observable callback counts.
5. Extend packed storage and sparse products to structured and
   complex problems, with dense checks for every new convention.

Follow the [E acceptance checks](e-series.md#acceptance) and
[shared agreement](shared.md). Start with an example and a failing
durable check. Iterate on named tasks. Set numerical budgets before
running independent Boost comparisons. Reassess after four rows
and inspect local Boost again after E232.

## Wave 49 · Joint and weighted marker estimates

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E193 | Estimate several quantiles in a single bounded stream. | Compare complete marker histories, duplicates and equal spacing. Check one probability against the existing P² stream. | [extended_p_square](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/extended_p_square.hpp) |
| E194 | Estimate one quantile with weighted markers. | Test sorted weighted startup, equal weights and zero-weight policy. | [weighted_p_square_quantile](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_p_square_quantile.hpp) |
| E195 | Share markers across several weighted quantiles. | Check ordered estimates and ranks against a sorted weighted sample. State approximation limits. | [weighted_extended_p_square](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_extended_p_square.hpp) |
| E196 | Estimate a cumulative distribution on adaptive markers. | Compare every intermediate boundary and ordinate with the reference. Exercise constant columns. | [p_square_cumul_dist](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/p_square_cumul_dist.hpp) |

## Wave 50 · Histograms and tails

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E197 | Choose regular density bins from an initial cache. | Check bootstrap replay, exact edges, constant ranges and outliers. | [density](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/density.hpp) |
| E198 | Accumulate probability masses using observation weights. | Check scaling, ignored rows, split cache boundaries and finite totals. | [weighted_density](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_density.hpp) |
| E199 | Retain an exact bounded lower or upper tail for quantile queries. | Use sorted prefixes including ties and reject queries beyond retained history. | [tail_quantile](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/tail_quantile.hpp) |
| E200 | Report the mean of an extreme tail. | Compare coherent and whole-order statistics on integral and fractional ranks. | [tail_mean](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/tail_mean.hpp) |

## Wave 51 · Weighted moments

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E201 | Maintain paired weighted means and covariance. | Compare centered two-pass and repeated-row models. Merge in different orders. | [weighted_covariance](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_covariance.hpp) |
| E202 | Compute weighted raw moments through a static degree. | Test zero weights, odd powers, scaling and overflow. | [weighted_moment](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_moment.hpp) |
| E203 | Maintain and merge weighted third central moments. | Check asymmetric fixtures, reflected samples, constant input and split identities. | [weighted_skewness](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_skewness.hpp) |
| E204 | Maintain weighted fourth central moments and excess kurtosis. | Test translated data and cancellation against a wide accumulator. | [weighted_kurtosis](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_kurtosis.hpp) |

## Wave 52 · Signal statistics

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E205 | Compute absolute Gini and its finite-sample correction. | Check the direct pairwise difference sum and repeated samples. | [statistics/signal_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/signal_statistics.hpp) |
| E206 | Measure Hoyer sparsity. | Test all-equal, one-hot, signed and extreme-scale vectors. | [statistics/signal_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/signal_statistics.hpp) |
| E207 | Report offset-invariant oracle SNR and decibels. | Check centered projections, perfect agreement and constant signals. | [statistics/signal_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/signal_statistics.hpp) |
| E208 | Estimate signal-to-noise ratio from second and fourth moments. | Use synthesized moments and reject unsupported kurtosis or an impossible mixture. | [statistics/signal_statistics](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/statistics/signal_statistics.hpp) |

## Wave 53 · Stable transforms

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E209 | Evaluate a logistic sigmoid and derivative without overflow. | Check symmetry, saturation, signed zeros and subnormal tails. | [special_functions/logistic_sigmoid](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/logistic_sigmoid.hpp) |
| E210 | Invert the sigmoid on probabilities. | Use high-precision differences at one half and the adjacent endpoints. | [special_functions/logit](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/logit.hpp) |
| E211 | Add two natural logarithms in log space. | Check equal arguments, negative infinities and wide separations. | [special_functions/logaddexp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/logaddexp.hpp) |
| E212 | Reduce an input span in log space. | Test translation, dominated terms and long ragged reductions. | [special_functions/logsumexp](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/logsumexp.hpp) |

## Wave 54 · Elementary differences

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E213 | Compute x raised to y minus one near unity. | Check tiny exponents, parity and cancellation. | [special_functions/powm1](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/powm1.hpp) |
| E214 | Compute powers of one plus a small increment. | Use adjacent unit values, integer exponents and domain boundaries. | [special_functions/pow1p](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/pow1p.hpp) |
| E215 | Compute the square root of one plus x minus one. | Check endpoint, very small values and a rationalized identity. | [special_functions/sqrt1pm1](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/sqrt1pm1.hpp) |
| E216 | Evaluate hyperbolic sine divided by its argument. | Check evenness, removable zero, series crossover and overflow. | [special_functions/sinhc](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/special_functions/sinhc.hpp) |

## Wave 55 · Reproducible word streams

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E217 | Add a splittable 64-bit engine and constant-time discard. | Match fixed seeds, wraparound offsets, copied state and scalar versus batched output. | [splitmix64](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/splitmix64.hpp) |
| E218 | Add the 256-bit plus-plus word stream. | Check initialization, rotation order and exact alignment after partial fills. | [xoshiro](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/xoshiro.hpp) |
| E219 | Add the 256-bit star-star word stream. | Test the alternative output transform on the same initial state. | [xoshiro](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/xoshiro.hpp) |
| E220 | Produce uniform doubles and batches of independent streams. | Match every output bit, range, discarded tails and resumed lanes. | [xoshiro](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/xoshiro.hpp) |

## Wave 56 · Objective minimization

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E221 | Find a local minimum in a bounded interval with interpolation safeguards. | Check quadratics, flat regions, boundary optima and evaluation limits. | [tools/minima](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/tools/minima.hpp) |
| E222 | Step a smooth objective with supplied gradients. | Reuse differentiable objectives and check exact quadratic steps. | [optimization/gradient_descent](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/optimization/gradient_descent.hpp) |
| E223 | Apply a momentum update with lookahead. | Compare the first several iterates and restarted state. | [optimization/nesterov](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/optimization/nesterov.hpp) |
| E224 | Optimize over a box with a finite draw budget. | Check bounds, deterministic proposals and best-so-far history. | [optimization/random_search](https://github.com/boostorg/math/blob/4786dccb6968cc60996879e6eefd19bcc8ad0f10/include/boost/math/optimization/random_search.hpp) |

## Wave 57 · Dense structure

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E225 | Store and access a rectangular banded matrix. | Check compact layout and reads on either side of the band. | [banded](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/banded.hpp) |
| E226 | Multiply by a banded matrix or its transpose. | Compare a full matrix model on ragged and zero bands. | [banded](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/banded.hpp) |
| E227 | Store unit and explicit triangular matrices. | Test hidden diagonal entries and illegal writes at both orientations. | [triangular](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/triangular.hpp) |
| E228 | Solve triangular systems over packed storage. | Check residuals, determinant-zero rejection and multiple right sides. | [triangular](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/triangular.hpp) |

## Wave 58 · Complex sparse products

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| E229 | Build canonical row storage for complex entries. | Check duplicates, exact cancellations and index validation. | [matrix_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/matrix_sparse.hpp) |
| E230 | Multiply a complex sparse matrix by a vector. | Use independent real and imaginary products and scalar tails. | [operation_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation_sparse.hpp) |
| E231 | Apply the adjoint without expanding a dense matrix. | Check inner-product duality and non-square shapes. | [operation_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation_sparse.hpp) |
| E232 | Multiply two complex sparse matrices. | Check output structure, cancellation and repeated contributions. | [operation_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation_sparse.hpp) |
