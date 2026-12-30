# Hyperbolic intervals and arctangent

[Implementation](../src/datastructures/interval_elementary.mojo) · [Real intervals](real-intervals.md) · [Fixed-point bounds](interval-elementary.md#fixed-point-bounds) · [Boost checks](references.md#boostinterval-hyperbolic-functions-and-arctangent)

Each function accepts any `RealInterval` and returns
a new closed enclosure of its real image. Empty
input maps to empty. Infinite endpoints denote
limits. There is no mutation, retained storage,
heap allocation or rounding-mode change. For binary64
the bounds on time and extra space are O(1). The
guarantee is containment. Endpoints can be conservative.

## E349 · Hyperbolic sine

`interval_sinh(x)` uses monotonicity and odd symmetry.
Reflect negative arguments, exchanging and negating
both bounds. Only one nonnegative evaluation is
needed for a singleton or for symmetric endpoints.
Zero is exact. Positive infinity gives an infinite
upper limit. Above 1024 use the bracket from the
largest finite value to positive infinity, since
e > 5/2 gives sinh(1024) > 2^1024.

For 0 < t < 2^−28 the positive series gives

    0 < sinh(t) − t < t³ < 2^−56 t.

The first omitted term is t³/6 and successive
terms have ratio below t². Relative spacing to
either neighbor of a positive finite binary64 value
in this range is at least 2^−53, including for
subnormals. Return t and its successor.

### Shared fixed-point pair

Use Q = 2^112, taking 1/Q as one unit. The remaining
positive input has an exact integer representation
at this scale. For t < 1/2 use the even and odd
parts of the [exponential series](interval-elementary.md#e289--natural-exponential)
through degree 29 directly. For z = t² ≤ 1/4
every exact Horner suffix is bounded by 4/3.
Each floored square, coefficient and product loses
less than a unit. Both chain errors are below five
units by induction, since 4/3 + 5/4 + 2 < 5.
Multiplying the odd part by t adds at most one
unit to half the previous bound. The omitted
series starting at degree 30 is below one unit
by the factorial bound 2(1/2)^30/30!. The common
16-unit allowance covers both components.

For t ≥ 1/2 take the same nearest integer k and
residual r as in the exponential, with 1 ≤ k ≤ 1477.
Compute the even and odd parts once. Their sum and
difference approximate exp(r) and exp(−r). As in
the exponential proof, each is within 2k+8 units
of the value for the exact residual t−k log 2.
In the shared scale 2^(k−1)/Q the desired values
are the difference and sum of the coefficients

    Q exp(r)     and     Q exp(−r) / 2^(2k).

Shift the smaller coefficient down by 2k bits,
or discard it when k ≥ 57 since its true magnitude
is below one unit. The extra floor costs less than
one unit. The error in either combined coefficient
is below 4k+20 units. Apply the established directed
integer conversion at this scale. The procedure
can enclose sinh(710) even when exp(710) overflows.

Run `pixi run test-interval-sinh` for the
[rational bounds](../tests/test_interval_sinh.mojo)
and `pixi run example-interval-sinh` for
[a signed interval](../examples/interval_sinh.mojo).

## E350 · Hyperbolic cosine

`interval_cosh(x)` uses even symmetry and monotone
growth on the nonnegative axis. For nonempty [a,b]
the least absolute argument is max(0,a,−b) and
the greatest is max(−a,b). Enclose those points
and take the outer endpoints. If the input contains
zero, the lower endpoint is exactly one, including
when both arguments are unbounded. Either infinite
end gives an infinite upper bound.

For 0 < t < 2^−28 the positive series gives
0 < cosh(t)−1 < t² < 2^−56. Use one and its
successor. At t ≥ 1024 use the same overflow
bracket as sinh. In between, use the even
component of the [shared pair](#shared-fixed-point-pair).
The [exact rational test model](../tests/hyperbolic_model.mojo)
forms numerator recurrences over the common
denominator 32^j j! for both parity classes.
At j = 40 the last term bounds all omitted terms.

Run `pixi run test-interval-cosh` for
[reflection and crossing tests](../tests/test_interval_cosh.mojo)
and `pixi run example-interval-cosh` to
[recover the interior minimum](../examples/interval_cosh.mojo).
