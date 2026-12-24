# Differentiating a function or measured data

Use [adaptive differences](../examples/adaptive_difference.mojo) when
the function can be evaluated at new points. Use a [Lanczos filter](../examples/lanczos_derivative.mojo)
on an existing uniformly sampled signal, especially when adjacent
differences amplify noise. For differentiable code written in terms of
jets or a tape, see [automatic differentiation](automatic-differentiation.md).

## Adaptive finite differences

`adaptive_difference[order, side](f, x)` accepts a scalar Float64 callback.
For a `DifferenceFunction` with lane-independent `evaluate[width]`, supply
`[order, side, width]` to group sample positions in one stencil. Defaults
are order 6, side 0 and width 1. Supported orders are 2, 4, 6 and 8.
Select side 0 for centered sampling, 1 for a forward estimate at a left
endpoint and −1 for backward sampling at a right endpoint. The caller
must ensure the sampled interval is in the function's domain.

Each level samples exactly order + 2 positions. One level is available
by setting `max_evaluations` to that count. A centered stencil visits
positive and negative offsets in pairs, from the nearest to the farthest.
A one-sided stencil starts at x and moves outward. Every level takes
fresh samples. Full SIMD groups use width 1, 2, 4 or 8 with a scalar
tail. The scalar callback and the SIMD policy receive the same points.

| Keyword | Default | Contract |
|---|---:|---|
| `step` | 0 | Finite and nonnegative. Zero selects an initial step from machine epsilon. |
| `abs_tol` | 1e−10 | Finite nonnegative absolute tolerance |
| `rel_tol` | 1e−10 | Finite nonnegative relative tolerance |
| `max_evaluations` | 128 | At least order + 2. A partial stencil is never started. |

For p = order choose the automatic step as
`max(1, abs(x)) * (factor * eps)^(1/(p+1))`. The respective factors for
orders 2, 4, 6 and 8 are 3, 11.25, 1/168 and 551.25, with eps = 2⁻⁵².
At every level represent the offset by subtracting x from x + h, or
x − h from x on the backward side. The [implementation](../src/datastructures/adaptive_difference.mojo)
checks that all sampled points are finite and strictly ordered on each
side before invoking f. This matters when halving an odd number of
units in the last place. Repeated halving can stop making progress.

### Weights and errors

A centered formula pairs `f(x + jh) − f(x − jh)` with weight

`(−1)^(j+1) r!² / (j (r−j)! (r+j)!)`, for j = 1 to r = p/2.

A one-sided formula pairs `f(x + side*j*h) − f(x)` with weight

`(−1)^(j+1) binomial(p,j) / j`, for j = 1 to p.

Divide the sum by h and negate for backward sampling. These weights
are the derivatives at zero of the Lagrange basis on the chosen grid.
The degree-p interpolant reproduces every polynomial through degree p.
For smooth functions the leading derivative truncation error is O(hᵖ)
in exact arithmetic. Coefficients are generated at compile time. The
additional pair or additional endpoint supplies a second formula at
radius r + 1 or degree p + 1. Accumulate the difference of the weights
on the same samples. The absolute slope correction plus epsilon times
the weighted absolute sample magnitudes divided by h gives a local
error estimate. Roundoff, nonsmoothness or cancellation may cause an
underestimate. It is not a guaranteed bound.

`AdaptiveDifference` contains the selected `value`, its `error` and
`step`, the total `evaluations` over all levels and a `DifferenceStatus`.
Stop with `tolerance_met` on the first estimate satisfying
`error <= abs_tol + rel_tol * abs(value)`. Otherwise halve the step.
On `budget_exhausted` or `step_limit` keep the earliest estimate with
the least reported error. A finite center and valid initial grid are
required. `DifferenceError` distinguishes these input failures, an
invalid tolerance or budget, nonfinite samples and nonfinite arithmetic.
A failed call cannot undo side effects of a scalar callback.

### Independent centers

`adaptive_differences[order, side, width](f, points)` groups centers
instead of positions. Provide a pure `DifferenceFunction` and the same
keyword options. Each lane maintains an independent best estimate and
stopping state. Inactive lanes repeat an active lane's grid, so no
extra domain is required. Only live samples count toward a center's
budget. The tail runs at width one. The result is a fresh list in
input order. Empty input still checks options and yields an empty list.
All overloads borrow their inputs. Any error discards partial results.

At fixed width w, k logical evaluations and n centers cost O(n + k + 1)
work plus callbacks for a constant-time function with O(pw) scratch
and O(n) output. One center uses O(k) work and O(p) scratch. The
[tests](../tests/test_adaptive_difference.mojo) include analytic
derivatives, a comparison with the existing [central difference](numerical-stability.md)
on quadratic input, invalid grids, callback counts and mixed stop reasons.

## Lanczos smoothing

`LanczosDerivative[d](spacing, radius=18, degree=3)` constructs a
reusable discrete least-squares filter. Use d = 1 for velocity or 2
for acceleration. With radius r and degree p, require positive finite
spacing, a positive representable scale `(1/(r*spacing))^d`, r ≥ 1 and
2 ≤ p ≤ min(8, 2r). The degree limit keeps the projection a low-degree
smoother. The table dimensions must fit addressable storage. Copying
takes O(rp) time and storage. Moving and `len(plan)` take O(1).
The length is the minimum signal length L = 2r + 1.

- `plan.apply[width, P](samples)` borrows at least L finite values
  and produces a fresh list with the same length. Use width 1, 2, 4
  or 8. The interior groups adjacent outputs across lanes with a scalar
  tail. Defaults are width 1 and `CompensatedSeries`. Pass `PlainSeries`
  for ordinary addition or supply a [SeriesAccumulator](series-summation.md).
- `plan.at[P](samples, i)` returns one estimate at a live index,
  requiring at least L values. It checks just the L samples in the
  selected window. Both queries leave the filter and input intact.
- `LanczosError` identifies invalid geometry, insufficient samples,
  an invalid index, the first nonfinite sample in the checked range
  by absolute position, or a nonfinite result. No partial output escapes.

At interior i center the fit on i. At each edge use the nearest complete
window and evaluate its polynomial at the requested position. This
includes both endpoints without padding or extrapolation. Uniform
spacing and finite values are required. The filter can smooth out
features smaller than a window. A larger radius changes the fitted
curve and the response to noise.

### Construction and cost

On the symmetric grid `t_j = (j − r)/r` use the discrete inner product
that sums values over all L nodes. Start with P₀ = 1 and P₁ = t. In
t times Pₖ₋₁, orthogonality leaves only Pₖ and Pₖ₋₂. Symmetry removes
the Pₖ₋₁ term. Self-adjointness of multiplication by t gives the
coefficient of Pₖ₋₂ as the squared norm of Pₖ₋₁ divided by that of Pₖ₋₂.
Subtract this term to form the next monic polynomial. Differentiate
the recurrence once or twice. The least-squares solution projects
the samples onto each basis polynomial, then adds the corresponding
derivative times the projection divided by the squared norm. Apply
the spacing scale at the end. See the matrix and polynomial models
in CLRS, fourth edition, chapters 28 and 30.

The [filter](../src/datastructures/lanczos_derivative.mojo) stores
basis values and derivative factors in O(rp) space and constructs
them in O(rp) work. A pair of endpoint projections is shared across
all edge outputs. At the center, odd symmetry gives pairwise
differences for d = 1 and even symmetry gives centered pair sums for
d = 2. Subtracting a local constant preserves the derivative and
makes constant signals give exact zero. A query costs O(r) for an
interior point or O(rp) near an edge. A full pass over n samples
costs O(nr + rp) including O(rp) for both boundaries, O(n) output
and O(p + width) scratch. These bounds assume constant-time lane
updates at fixed width.

The [tests](../tests/test_lanczos_derivative.mojo) verify moments,
a direct five-point fit, both endpoints, offset spans, noisy signals,
finite checks and both accumulation policies. See the [Boost
configuration](references.md#derivative-panels) and [wave review](e-series/review-wave12.md).
