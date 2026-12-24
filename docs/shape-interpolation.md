# Choosing a curve on nonuniform samples

Use [PCHIP](../examples/pchip.mojo) for data where a flat interval must
stay flat and each rise or fall must keep its direction. Use
[modified Akima](../examples/makima.mojo) for a local fit when modest
overshoot is acceptable. Supply derivatives to
[CubicHermite](interpolation.md#c38--cubic-hermite-curves),
[QuinticHermite](../examples/quintic_hermite.mojo) or
[SepticHermite](../examples/septic_hermite.mojo) to prescribe the
first, first two or first three derivatives at every knot.

| Constructor | Inputs at each x | Continuity | Highest exposed derivative |
|---|---|---|---|
| `pchip(x, y)` | value | C¹ | 1 |
| `makima(x, y)` | value | C¹ | 1 |
| `QuinticHermite(x, y, dy, d2y)` | value, slope, curvature component d²y/dx² | C² | 2 |
| `SepticHermite(x, y, dy, d2y, d3y)` | the previous three and d³y/dx³ | C³ | 3 |

Pass Float64 spans. Inputs may overlap. The curve owns copies, so caller
edits, moves and destruction do not affect it. A copy of the curve owns
its own arrays. Require equal lengths n ≥ 2, strictly increasing finite
knots, finite adjacent differences and finite observations in derivative
order. Use physical derivatives with respect to x. All queries are
read-only and stay within the closed axis. Knots return their stored
observations directly, preserving signed zeros. One value or derivative
takes O(log n) worst-case work and O(1) scratch with binary search.

All four constructors and copies take O(n) work and retained space.
The cubics store three arrays and use temporary O(n) secant storage.
The higher orders store four or five arrays with constant extra scratch.
Batch calls return new lists in input order. Empty queries produce an
empty list, and a failure never exposes a partially filled list.

## Cubic slope rules

Both [factories](../src/datastructures/shape_cubic.mojo) return an
ordinary `CubicHermite`. Pass optional finite `left_slope` and
`right_slope` keyword arguments to override either computed endpoint.
For two knots both estimates default to the secant, giving a straight
line. A custom `CubicSlopeRule` implements `slopes(x, values)` on
validated read-only spans, returns an owned `List[Float64]` and may
raise `InterpolationError`. Pass the rule to `CubicHermite(x, y, rule=r)`.
The constructor checks the returned length and finiteness. Add the
rule's work and temporary storage to the O(n) copy and validation.
See the [user-defined rule test](../tests/test_pchip.mojo).

Construction accepts compile-time widths 1, 2, 4 and 8, defaulting to
the target SIMD width for Float64. Shifted unaligned loads form disjoint
groups of differences and then of interior tangents. Full groups only
touch live samples. Scalar code handles width one and the remainder.
An overflowing ordinate subtraction gets a scaled secant calculation.
A quotient that overflows, or rounds a nonzero change to zero, fails.

### Preserving direction

Let p and q be successive secants and a and b their respective positive
interval widths. PCHIP sets the interior tangent to zero if either
secant vanishes or their signs differ. Otherwise the tangent is

    (w₁ + w₂) / (w₁ / p + w₂ / q),   w₁ = a + 2b,   w₂ = 2a + b.

Divide spacings by their maximum, factor out the smaller secant
magnitude and bound the result by the larger. This avoids reciprocal
overflow. Default end tangents are the end secants.

A flat interval has zero tangents. On any nonflat interval divide both
end tangents by its secant to obtain α and β in [0,3]. Each denominator
weight in the formula is at least one third of the total. The normalized
slope is affine in α and β at each fixed position t ∈ [0,1]. At the four
corners its values are 6t(1−t), 3(1−t)², 3t² and 3(1−2t)², all
nonnegative. Thus each segment is monotone in exact arithmetic.
Rounding and user-specified end tangents need separate consideration.

### Modified Akima

For four ordered secants a,b,c,d around the knot define
W(x,y) = |x−y| + |x+y|/2. With L = W(a,b) and R = W(c,d), use
(Rb + Lc)/(L + R), taking zero when both weights vanish. Extend the
first two and last two secants linearly to supply two missing neighbors
on each side. This rule also determines the interior slope for three
samples. The endpoint itself only uses the two closest secants.
Large or small stencils scale the two pairs separately and combine
mantissas with exponent differences. This preserves a small tangent
even when the two scales differ by more than the range of Float64.
The [Akima tests](../tests/test_makima.mojo) include values 0,0,1,1
on consecutive integers. The initial slope is −0.375, so the first
interval dips below zero.

Use `value(x)` or `derivative(x)` on either cubic. Use `values_sorted(q)`
or `derivatives_sorted(q)` for Q nondecreasing queries, allowing repeats.
These take O(n + Q) worst-case work, O(1) scratch and O(Q) output
space. Domain, order and arithmetic checks proceed per query.

## Higher derivative data

The two [higher Hermite types](../src/datastructures/higher_hermite.mojo)
specialize the same kernel at k = 2 or 3. Use `value(x)` or
`derivative[d](x)` with d = 1…k, defaulting to 1. For a batch, choose
`values[w](q)` or `derivatives[d,w](q)` for arbitrary order and
`values_sorted[w](q)` or `derivatives_sorted[d,w](q)` for nondecreasing
queries. Width w has the same choices and default as cubic construction.
All forms check domain and, when requested, order from left to right
before evaluating any batch point.

In the arbitrary-order kernel each lane holds a bracket [lo,hi]
containing its point with lo < hi. Replace lo by mid if x[mid] ≤ q,
otherwise replace hi. A one-interval bracket stays fixed while wider
ones halve. Gather only validated knot indices, including for the last
endpoint. This takes O(1 + Q log n) work for fixed w. Sorted lookup
advances one shared cursor at most n−2 times and broadcasts its index
when a whole block fits in one interval. The bound is O(n + Q).
Each batch uses O(w) scratch and O(Q) output, with scalar tails.

### Why these polynomials interpolate

Write h for the interval width and t for distance from the left divided
by h. The left basis for the j-th datum in normalized coordinates is

    Hⱼ(t) = (tʲ / j!) (1−t)^(k+1) Σₘ binom(k+m,m) tᵐ,   0 ≤ m ≤ k−j.

The sum truncates the power series for (1−t)^(−k−1). Hence at zero
Hⱼ agrees with tʲ/j! through degree k. At one it vanishes through
derivative k. Reflecting it and multiplying by (−1)ʲ gives the
right basis. Multiply each j-th physical derivative by hʲ.
The resulting degree is at most 2k+1. A difference of two solutions
would have zeros of multiplicity k+1 at both ends and therefore be
identically zero. Matching data on shared knots gives Cᵏ continuity.

For derivative d, use h^(j−d) and an additional right-hand sign
(−1)ᵈ. At compile time differentiate (1−t)ᵃP(t) by replacing P
with (1−t)P′−aP and decreasing a. Coefficients stay integral before
division by j!. The compiler checks each zero coefficient removed for
factoring. Horner steps use explicit fused multiply-add. The two
value bases sum to one, allowing a nearby value plus a correction for
d = 0 and a single difference otherwise.

The common path combines normalized powers with physical distances.
For very small normalized distances or extreme spacings, or a nonfinite
intermediate result, evaluate the affected lanes with normalized
products and a compensated sum on a shared exponent. An observation
of nonzero magnitude below 1e−180 selects that path for the curve.
This avoids losing a representable product to a zero rounded weight.
It does not guarantee small relative error under cancellation.
See the [quintic](../tests/test_quintic_hermite.mojo) and
[septic](../tests/test_septic_hermite.mojo) polynomial and range tests.

## Errors and evidence

`InterpolationError` distinguishes `invalid_shape`, `invalid_axis`,
`nonfinite_data`, `nonfinite_argument`, `out_of_domain`,
`decreasing_query` and `arithmetic_failure`. A valid input can still
produce an unrepresentable result. No extrapolation or clipping is
performed. Consult the [comparison procedure](references.md#shape-interpolation-panels)
and [wave 13 measurements](e-series/review-wave13.md) for the numerical
budgets, Boost overlap and measured workloads.
