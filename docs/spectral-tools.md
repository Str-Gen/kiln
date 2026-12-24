# Chebyshev series, Jacobi polynomials and spherical harmonics

Use the [Chebyshev example](../examples/chebyshev.mojo) when the
coefficients are known. Use the [transform example](../examples/chebyshev_transform.mojo)
to fit a function. The [Jacobi](../examples/jacobi.mojo) and
[spherical harmonic](../examples/spherical_harmonic.mojo) examples
evaluate individual basis functions at several points.

All inputs are Float64 unless identified otherwise. A batch borrows
its inputs unchanged for the call and returns an owned list in input
order. Empty inputs give empty results after validating shared
parameters. Compile-time widths 1, 2, 4 and 8 default to one. Full
groups may begin at any element. Short groups use valid repeated
points or scalar tails. The first failing index in a batch determines
the `SpecialFunctionError`. Scalars and shared parameters use index
zero. Nonfinite inputs raise `nonfinite_argument`, invalid finite
parameters raise `domain` and results outside representable range
raise `overflow`. Very small values can round to zero. No operation
changes the inputs or uses mutable global state.

## Series on a closed interval

`ChebyshevSeries(c, lower=-1, upper=1)` copies n finite coefficients
from a borrowed span. Require finite a = lower < b = upper. The
first nonfinite coefficient gives its own index. With
t = (2x−a−b)/(b−a), the represented function is

`f(x) = c[0]/2 + c[1] T_1(t) + … + c[n−1] T_(n−1)(t)`.

**Halve the first term.** The constant 3 is represented by [6].
An empty sequence represents zero. Construction and independent
copy take O(n+1) time and space. Moves take O(1).

| Operation | Result | Work and additional space |
|---|---|---|
| `lower()`, `upper()` | The two endpoints | O(1) |
| `coefficients()` | Immutable span in index order. Keep the owner alive and unchanged through the borrow. | O(1) |
| `value(x)` | Evaluate at a ≤ x ≤ b, including when coefficients are empty | O(n+1) work, O(1) space |
| `values[width](xs)` | Evaluate k arguments | O(1+k(n+1)) work, O(width) scratch and k result slots |
| `derivative()` | Independent series for df/dx. Empty for constant or empty input. | O(n+1) work, O(1) scratch and max(0,n−1) coefficients |
| `integral()` | Definite integral from a to b, zero for the empty series | O(n+1) work, O(1) space |

For the interior, start two Clenshaw registers at zero. Processing
j from n−1 down to one maintains
`b_j = c[j] + 2t b_(j+1) − b_(j+2)`. Substituting
`2t T_j = T_(j+1) + T_(j−1)` makes intermediate contributions
cancel, leaving `c[0]/2 + t b_1 − b_2`. At |t| ≥ 3/4 use the
endpoint s = sign(t) and difference `d_j = b_j − s b_(j+1)`.
The equivalent recurrence
`d_j = c[j] + 2(t−s)b_(j+1) + s d_(j+1)`
finishes with `c[0]/2 + (t−s)b_1 + s d_1`. Form t−s from the
distance to the closer endpoint. This avoids the loss of that
distance when rounding a coordinate close to ±1. The central
calculation preserves the residual of a+b. Scaling the endpoints
and argument together leaves room for their sums and differences.
A wide-exponent fallback handles tiny coefficients and nonfinite
intermediates. It does not extend significand precision.

For the derivative, T′_j = j U_(j−1). In the halved-constant
convention U_(j−1) contributes twice each earlier T of opposite
parity. Two reverse sweeps accumulate j c[j] and scale each suffix
by 4/(b−a), including the derivative of the affine map. Check
computed coefficients in increasing order for overflow. For the
integral, odd terms vanish and positive even j contribute
`−(b−a)c[j]/(j²−1)`. Use separate binary exponents so that a
large interval can offset a small coefficient before rounding.

## Fitting a function

`chebyshev_interpolate(f,n,lower=-1,upper=1)` returns exactly n
coefficients for 1 ≤ n ≤ 2²⁴. Use a scalar callable or implement
`SIMDRealFunction.evaluate[width]` and pass the width as a compile-time
argument. Each lane must compute the same pure function independently.
The [quadrature](integration.md) trait `SIMDIntegrand` names this
same interface. Each grid visits the roots
`t_j = cos(π(j+1/2)/n)` for j = 0…n−1 from right to left, mapping
them into the interval. Report the first nonfinite sample by its
index within the current grid. One scalar call per node or
⌈n/width⌉ policy calls suffice. Any extra lane repeats the last node.

On this grid the cosine columns are orthogonal with squared norms
n for k=0 and n/2 otherwise. The transform
`c[k] = (2/n) Σ f(x_j) cos(πk(j+1/2)/n)` therefore reproduces the
samples under the first-coefficient convention. Place even samples
in order and odd samples in reverse at the opposite end. A real
[FFT](cardinal-interpolation.md) of this permutation gives the DCT-II
after a phase rotation by −πk/(2n). Pair k and n−k using conjugate
symmetry. Handle the constant and, for even n, Nyquist term once.
Scale very large or very small samples by an exact power of two
before the FFT. Restore that exponent on the result. Including grid
construction, work is O(n log(n+1)) plus sampling and temporary
space is O(n). Each interpolation builds its own transform tables.

`chebyshev_approximate(f,lower=-1,upper=1,*,tolerance=500ε,max_refinements=16)`
uses the same function and width conventions, with binary64
ε = 2⁻⁵². Require a finite tolerance strictly between zero and one
and one to 16 grids including the initial 256 roots. Double the
grid until at least ten trailing coefficients have magnitudes
strictly below tolerance times the largest magnitude. Discard
that whole tail. Return an empty series for an all-zero grid.
Raise `convergence_failure(0)` if the budget is exhausted. For
the largest grid size n, the geometric sum gives fewer than 2n
samples, O(n log(n+1)) total work aside from function calls and
O(n) peak space.

The stopping rule estimates coefficient decay. Oscillations can
alias on a finite grid. A function zero at the sampled roots can
still be large between them. Check additional points when the
frequency content is uncertain. A small coefficient error can be
magnified by differentiation. Use a fixed order for predictable
sampling and storage.

## Three polynomial families

Use integer degree 0 ≤ n < 2³¹ and finite x, including x outside
[−1,1]. Each scalar takes O(n+1) time and O(1) space. Its
`_many[width]` form takes the point span as the final argument,
with O(1+k(n+1)) work, O(width) scratch and k output slots.

| Call | Convention |
|---|---|
| `chebyshev_t(n,x)` | T₀=1, T₁=x |
| `chebyshev_u(n,x)` | U₀=1, U₁=2x |
| `chebyshev_t_prime(n,x)` | Zero for n=0, otherwise n U_(n−1)(x) |
| `jacobi[derivative=0](n,alpha,beta,x)` | P₀=1 and P_n(1) = binomial(n+α,n). Require finite α,β > −1. |

Both Chebyshev recurrences double x times the previous value
and subtract its predecessor. At ±1 the ordinary recurrence uses
only exact integers through the supported degrees. Keep it there.
Near those points apply the [endpoint correction](orthogonal-bases.md).

`jacobi_many[width,derivative=0]` shares the scalar shape and
degree requirements. Accept derivative order d from 0 to 16.
When d>n return zero. Otherwise evaluate degree n−d with α+d and
β+d and multiply by the product of (n+α+β+j)/2 for j=1…d.
This follows by repeated differentiation of the binomial expansion.
Store the product with an independent binary exponent.

For Jacobi degree k ≥ 2 put u=k+α−1, v=k+β−1, z=u+v and
h=k+α+β. In the shared three-term recurrence the coefficients of
x, the constant, the subtracted previous term and the divisor are

`((z+1)(z+2)z, (z+1)(α−β)(α+β), 2uv(z+2), 2khz)`.

The linear anchor is ((α+β+2)x+α−β)/2. Sum the positive offsets
α+1 and β+1 first near the limiting shapes. For shapes above
10¹⁰⁰ the implementation takes the leading ratios before forming
the products to avoid overflow. Corrections smaller than the
precision of those ratios can matter near cancellations.

At the right endpoint, successive values have ratio (k+α)/k.
The shared first-difference recurrence uses this ratio to preserve
small departures from x=1. The left uses
`P_n^(α,β)(−x) = (−1)^n P_n^(β,α)(x)`. A mixed SIMD group
selects the appropriate shape order per lane. At extreme shapes
only the exact endpoints use this shortcut.

## Complex spherical harmonics

`spherical_harmonic(n,m,theta,phi)` returns `std.complex.ComplexFloat64`.
Theta is the polar angle, phi the azimuth, both finite and in
radians. Use the same degree range as above. Any signed integer
order with |m|>n gives zero. Otherwise for 0 ≤ m ≤ n and
0 ≤ θ ≤ π use

`Y_n^m = sqrt((2n+1)(n−m)! / (4π(n+m)!)) P_n^m(cos θ) exp(i m φ)`.

Include the Condon–Shortley phase. Negative orders satisfy
`Y_n^(−m) = (−1)^m conjugate(Y_n^m)`. Outside the principal
polar range continue with the signed sine factor, so reversing θ
and adding π to φ leaves the answer unchanged.

`spherical_harmonic_many[width](n,m,theta,phi)` checks degree and
equal lengths before inspecting pairs. Unequal lengths raise
`length_mismatch`. The scalar takes O(n+1) work and O(1) space.
The batch takes O(1+k(n+1)) work, O(width) scratch and k owned
complex slots. The empty batch does not construct an order factor.

For h=|m| the initial amplitude is

`(−sin θ)^h / sqrt(4π) · ∏ sqrt(1+1/(2j))` for j=1…h.

This is the normalized diagonal term after cancellation of the
factorials. Compute the order-only factor once per batch. Form the
sine power by squaring. For degree l>h rescale the associated
Legendre recurrence by the ratio of successive normalizations.
Divide by `sqrt((l−h)(l+h)(2l−1)/(2l+1))`. The multiplier on
the current term is (2l−1)cos θ. The subtracted coefficient is
zero on the first step, then
`sqrt((l−1−h)(l−1+h)(2l−1)/(2l−3))`. The endpoint correction
uses half angles for |cos θ|−1. A tiny initial factor can precede
a representable result, so retry those lanes with separate exponents.

An FMA recovers the rounding residual of mφ before combining
the two phase rotations. If even this product exceeds binary64
range, exponentiate the unit complex value for φ by squaring.
The pinned stdlib supplies the complex types, trigonometric
operations and SIMD arithmetic. Kiln supplies the recurrences,
normalization and range checks.

The work bounds follow the loop invariants and transform recurrence
in CLRS, fourth edition, chapters 2, 4 and 30. See the [wave review](e-series/review-wave22.md)
for independent expansions, quadrature and cross-library results.
