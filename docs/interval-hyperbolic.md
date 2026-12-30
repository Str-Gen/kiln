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

## E351 · Hyperbolic tangent

`interval_tanh(x)` uses the odd, increasing mapping
from E349, with limits ±1 and exact zero. For
0 < t < 2^−28 integrate 1−tanh′(s) = tanh²(s) ≤ s²
to bound t−tanh(t) by t³/3. Use the predecessor
of t and t itself. For t ≥ 20 the difference from
one is 2/(exp(2t)+1) < 2^−53. Use the predecessor
of one and one. For instance e > 8/3 suffices
for this inequality.

Otherwise divide the two components at their
shared scale. Write A and B for the approximate
odd and even coefficients in real units. The
small branch has 1 ≤ B < 1.13. In the reduced
branch the denominator is within (4k+20)/Q of
exp(r)+exp(−r)/4^k, with the exact residual
|r| < 0.35 and k ≥ 1. Hence 0.7 < B < 1.8.
The quotient error from both series is below
4 times their common bound, since the true ratio
is at most one and division by B costs less than
a factor of two. Double both components when B
is below one. This puts the denominator in [1,2).

### Reciprocal refinement

Let d be the integer denominator in [Q,2Q). Start
with the integer estimate

    r = floor(2^124 / floor(d / 2^50)) × 2^50.

The denominator floor has relative error below
2^−62. The outer floor loses less than 2^−62 in
the real estimate r/Q. Thus |1−dr/Q²| < 2^−59.
One Newton step R ← R(2−DR) on R = r/Q and
D = d/Q squares that relative error. The exact
step is within one unit of the true reciprocal.
The inner product floor contributes less than two
units after multiplication by R < 2 and the outer
floor less than one. The final numerator is below
two, so multiplying by this reciprocal and flooring
costs less than nine further units in the ratio.
Use four times the pair error plus twelve units
before rounding out. All reciprocal products have
nonnegative arguments below two. Even immediately
below t = 20 the distance to one exceeds this
error budget by many orders of magnitude.

Run `pixi run test-interval-tanh` for
[exact ratio bounds](../tests/test_interval_tanh.mojo)
and `pixi run example-interval-tanh` for
[a saturated interval](../examples/interval_tanh.mojo).

## E352 · Arctangent

`interval_atan(x)` returns a radian enclosure using
odd symmetry, monotonicity and the limits ±π/2.
At t = 0 return zero. For 0 < t < 2^−28 integrate
s²/(1+s²) to see that t−atan(t) < t³/3. Use
the predecessor and t. At t ≥ 2^56 the distance
to π/2 is at most 1/t ≤ 2^−56. Widen the floored
half-pi constant by 2^56+1 fixed-point units.
At one use the quarter-pi constant with one unit
of error. Both constants follow from
[Machin's formula](../tests/test_interval_sin.mojo).

For larger-than-one finite inputs below the cutoff,
normalize t = D·2^e with 1 ≤ D < 2. Use the
[reciprocal](#reciprocal-refinement) of D and a
right shift by e to enclose the reduction error
in 1/t by five units. The final angle is π/2
minus the reduced angle. Otherwise start with the
exact fixed-point t. With the resulting u in [0,1)
take a pivot b = 0 for u ≤ 1/5, b = 1 for u > 2/3,
and b = floor(Q(√2−1))/Q between those thresholds.
Use the subtraction identity

    atan(u) = atan(b) + atan((u−b)/(1+ub)).

For the middle case use π/8 for atan(b), since
tan(π/8) = √2−1. An integer square comparison in
the tests verifies the rounded pivot. This change
costs below one unit because the derivative of
atan is bounded by one. The other angles are zero
and π/4. The quotient denominator is in [1,2)
since the binary64 neighbors of one are many
units away and t = 1 was removed. Its product
floor costs below one unit in the quotient. The
reciprocal and final product add below five units.
The sign of u−b is taken before multiplication.

For each fixed pivot the corrected argument grows
monotonically with u. Checking the endpoints of
each region with 0.414 < √2−1 < 0.415 gives
absolute value below 0.21, including the fixed-point
errors. For its magnitude a take z = a² and
sum the alternating series as

    a (A(z²) − z B(z²))
    A(y) = Σ y^j/(4j+1)     B(y) = Σ y^j/(4j+3).

Use j = 0…12. The omitted term a^53/53 is
below one unit. The squared variable z² has error
below two units. Each Horner suffix is bounded by
16/15, with error below five units by induction
since 2·16/15 + 5/16 + 2 < 5. Multiplying B by z
costs below four units including the input errors.
The final multiplication and truncation of the
series give less than eight units in all. Two
angular subtractions cost at most two constant
units. A 48-unit allowance covers the reductions,
series and constants before directed conversion.

Run `pixi run test-interval-atan` for
[alternating bounds and reciprocal identities](../tests/test_interval_atan.mojo)
and `pixi run example-interval-atan` for
[an unbounded slope](../examples/interval_atan.mojo).
