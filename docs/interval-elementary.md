# Interval elementary functions

[Implementation](../src/datastructures/interval_elementary.mojo) · [Comparison procedures](references.md#boostinterval-elementary-functions)

Use these functions with [RealInterval](real-intervals.md). Each
accepts any interval, restricts it to the real domain and returns
a new **closed enclosure**. Empty input or an empty restricted
domain gives the empty set. Infinite endpoints denote limits.
No operation mutates an input, retains a borrow, allocates on the
heap or changes the hardware rounding mode. Worst-case time and
space are O(1) for binary64.

The guarantee is containment. Endpoints can be conservative.
The proof uses integer arithmetic and explicit outward rounding.
Pinned stdlib elementary functions provide point comparisons in
tests without assuming a specific ulp guarantee.

## Fixed-point bounds

Set Q = 2¹¹² and call Q⁻¹ one unit. Use signed 128-bit integers.
For magnitudes below 2Q split at B = 2⁵⁶. Write a = hB+l and
b = jB+m with 0 ≤ l,m < B. The exact floor of ab/Q is

    hj + floor((hm+lj+floor(lm/B))/B).

The cross-term numerator is below 5Q. This avoids forming a
224-bit product and loses less than one unit. A further floor
division by a positive integer d gives floor(ab/(Qd)) exactly.

For a signed bound v with scale 2ᵏ/Q, round its absolute value
outward, exchanging directions on negative numbers. If v ≠ 0
let h be its highest set bit in magnitude. The leading exponent
is h+k−112. Retain the leading 53 bits at normal exponents or
truncate to a multiple of 2⁻¹⁰⁷⁴ in the subnormal range. Increment
the retained integer only for upward rounding with discarded
nonzero bits. Add the biased exponent minus the implicit bit for
normal results. A carry naturally crosses into the next binade.
Positive values below the first subnormal round to zero or that
subnormal. Overflow rounds to the largest finite value or infinity.

## E289 · Natural exponential

Call `interval_exp(x)`. The exponential increases on the entire
real line. Evaluate the left endpoint downward and the right
upward. Use zero and positive infinity as unbounded limits.
A zero input gives exactly one. Since e > 2, inputs at least
1024 or at most −1075 admit the overflow or underflow bracket
directly. For 0 < |x| < 2⁻⁵⁵ the derivative is less than two
between zero and x. Take one and the adjacent number toward
the sign of the change.

The remaining x have exact fixed-point representations because
binary64 has 53 significant bits. For |x| < 2⁻⁴⁹ the square of
Qx fits below 2¹²⁶. Enclose exp(x) between

    1 + x + x²/2          and          1 + x + x²/(2−x).

The Taylor remainder past degree two has the sign of x.
The second expression equals (2+x)/(2−x), whose logarithm
2 atanh(x/2) is at least x for x ≥ 0 and at most x for x ≤ 0.
Round the smaller correction down and the larger up. This
resolves second-order crossings of grid points near one.

For larger |x| use L = floor(Q log 2), checked with the rational
series 2 atanh(1/3). Round Qx/L to a nearest integer k, with
|k| ≤ 1,551. The fixed residual r = x−kL/Q differs from
x−k log 2 by at most 1,551 units. Both magnitudes are below 0.35.
Thus the error in exp(r) is below 3,102 units by the derivative
bound two. All reduction integers fit below 2¹²³ in magnitude.

Evaluate the degree-29 Taylor sum as A(z) + r B(z) with z = r².
A uses the fifteen even reciprocal factorials and B the fifteen
odd ones, shared with the trigonometric series. Interleave both
Horner recurrences. Each exact suffix is at most 1/(1−0.123) < 1.15.
Squaring loses less than one unit. By induction the error in
either chain is below four units since 1.15 + 0.123·4 + 2 < 4,
including floors of the coefficient and product. Recombination
gives less than 4 + 0.35·4 + 1 units of error. The remainder is
at most 2·0.35³⁰/30!, less than one unit. Widen by 2|k|+8 units
to include reduction and apply 2ᵏ during final rounding.

Run `pixi run test-interval-exp` and `pixi run example-interval-exp`.
The [tests](../tests/test_interval_exp.mojo) include exact integer
Taylor bounds for both signs, monotonicity, the reduction constant,
second-order crossings and gradual underflow. The
[example](../examples/interval_exp.mojo) bounds exponential decay.

## E290 · Natural logarithm

Call `interval_log(x)`. Ignore nonpositive points. A wholly
nonpositive argument yields empty. When positive arguments can
approach zero, the lower limit is −∞. Use +∞ for an unbounded
upper endpoint. On positive finite endpoints use monotonicity.

Write x = 2ᵏm with 3/4 ≤ m < 3/2. Count leading zeros even for
subnormals to place the leading bit at position 52. Halve the
normalized mantissa and increment k if it reaches 3/2. Both
the numerator n and denominator d of m are at most 2⁵³.
Use the exponential's constant L to enclose Qk log 2 between
kL+min(k,0) and kL+max(k,0). Here |k| ≤ 1,074. A power of two
needs no further terms and log(1) returns exactly zero.

Set t = |n−d|/(n+d) ≤ 1/5. Then |log m| = 2 atanh(t).
Compute floor(Qt) by base-2⁵⁶ long division. Each dividend fits
below 2¹¹¹. For u = t² evaluate by Horner's rule

    2t (1 + u/3 + u²/5 + … + u²⁵/51).

The omitted tail is at most 2t⁵³/(53(1−u)), less than one
unit. All intermediate terms are nonnegative. Round each down
including the compile-time reciprocal coefficients. The error
in u is below 1.4 units since t is truncated by less than a
unit. Split the polynomial in u as A(u²)+u B(u²). Interleave
the two chains of thirteen coefficients, with denominators 4j+1
and 4j+3. The squared variable u² loses less than 1.12 units
since u ≤ 1/25. Its Horner suffixes are below 1.01. By induction
both chains lose less than four units each since
1.12·1.01 + 4/625 + 2 < 4. Recombination adds the errors of
both chains, the error in u and another floor, giving less than
4 + 4/25 + 1.4·1.01 + 1 < 6.6 units. The final multiplication by
t and doubling give less than 2(25/24 + 6.6/5 + 1) units before
the omitted tail.
Thus the computed magnitude and that value plus eight units
enclose |log m|. Apply the sign of n−d before combining with
the k log 2 bounds.

Run `pixi run test-interval-log` and `pixi run example-interval-log`.
The [tests](../tests/test_interval_log.mojo) use exact rational
bounds from successive partial sums of log(1+x), all binary
power exponents, neighboring inputs around one and monotone
images. The [example](../examples/interval_log.mojo) applies
the domain cut to a probability that may be zero.

## E291 · Sine in radians

Call `interval_sin(x)`. Zero maps to exactly zero. For
0 < |x| ≤ 2⁻²⁷, use |x| and the preceding binary64 value,
reflecting for negative x. The distance from |x| is at most
|x|³/6, less than one downward spacing even at a binade boundary
or in the subnormal range. Elsewhere use the reduction below.

### Quarter turns

The [native test](../tests/test_interval_sin.mojo) certifies both
integer constants. At scale 2¹⁴⁰⁸ compute 16 atan(1/5)−4 atan(1/239)
from 320 and 100 alternating terms. This is π by the tangent
addition law. Four times the first angle has tangent 120/119.
Subtracting the second gives tangent one in the first quadrant.
Each floored magnitude and each omitted tail costs less than one
unit at this scale. The test widens by 8,192 units, more than
16·321 + 4·101. Both bounds give the same floor for Qπ/2.
Cross-products establish the two inequalities defining
C = floor(2¹²⁸⁰·2/π).

For 2⁻⁵⁵ ≤ |x| ≤ 0.75 use x exactly with quarter index zero.
Below this threshold also retain index zero and conservatively
allow an endpoint at the origin during extrema checks. For larger
arguments use a window of the binary64 significand product with C.
Write |x| = m·2^(s−1074). Then

    floor(m C / 2^(1280+1074−s−112))

gives Q times the approximate quarter count rounded down.
Extract three integer and 112 fractional bits. Adding half
and discarding the fraction gives a nearest quarter index
modulo eight. Subtract the chosen integer to obtain a signed
fraction in [−1/2,1/2]. Reflect both for negative x. Each
64-by-53-bit product plus carry fits in 128 bits.

Even the largest finite |x| incurs less than 2⁻²⁵⁶ absolute
quarter error from C. To include the finer scale below, let
j = floor((1280+1074−s−144)/64). Multiply only limbs j−1 through
j+3, padding the high end of C with zeros. Here 2 ≤ j ≤ 18.
Higher limbs cannot reach the requested bits. The omitted low
part is below 2^(64(j−1)). Since m < 2⁵³ its product contributes
less than 2⁻¹¹ of even a 2⁻¹⁴⁴ unit in the quarter count.
Including truncation, the fraction error stays below 1.001
units at either scale. Multiply by floor(Qπ/2) with the
fixed-point product.
Converting the fraction error to radians, truncating π/2 and
flooring the product cost less than four units together. The
true residual for that index has magnitude below 0.786.

When the computed fraction has magnitude below 2⁻⁴⁹, read the
product again 32 bits lower. At scale 2¹⁴⁴ every integer quarter
vanishes modulo 2¹²⁸. The signed fractional part relative to the
chosen quarter fits in 97 bits. Multiplying by the same π/2
constant costs less than four **finer** units including reduction
since the residual is below 2⁻⁴⁸. Its sine differs from the
residual by less than one finer unit. Widen by five finer units.
For cosine use one and its predecessor since 1−cos r ≤ r²/2.

### Reduced series and extrema

For other residuals evaluate the degree 29 sine or degree 28
cosine series, selecting the series and sign by quarter index.
Factor out the argument for the odd series. Both polynomials
use fifteen reciprocal factorials and Horner evaluation in
the squared magnitude. Alternate subtraction from the coefficient.
All exact suffixes are between zero and one. The integer recurrence
also stays nonnegative since floored coefficients decrease and
the squared argument is below 0.62.

The squared argument loses less than one unit. With an inner
error below eight units, the next error is below 0.62·8 + 3 < 8,
counting coefficient, argument and product truncation. A final odd
multiplication costs at most 0.786·8 + 1 units including propagated
error. The first omitted term bounds either tail by at most
0.786³⁰/30!, less than one unit. Both functions have derivative
bounded by one. Adding the argument reduction error gives less
than sixteen units. Round outward and intersect with [−1,1].

For an unbounded interval or a computed width at least seven
radians return [−1,1]. This cutoff has ample margin beyond 2π
even after rounding the subtraction. Otherwise the ordered
nearest quarter indices differ by at most five, so subtraction
modulo eight recovers the full count. The rounded count increases
monotonically since the truncated positive multiplier can only
increase with |x| as j decreases. Discarding multiples of eight
quarters preserves the modular difference.
Enumerate every quarter from the first through the last. Exclude
an endpoint quarter only when the residual bound proves it
outside. Add +1 for indices congruent to one modulo four and
−1 for three. Between those extrema sine is monotone, so the
hull with both endpoint enclosures is sufficient.

Run `pixi run test-interval-sin` and `pixi run example-interval-sin`.
Tests also cover rational alternating sums, odd symmetry, every
binary exponent field, close approaches to zero and the largest
finite argument. The [example](../examples/interval_sin.mojo)
bounds a rotating arm near its highest point.

## E292 · Cosine in radians

Call `interval_cos(x)`. The identity cos x = sin(x+π/2) lets
the same [reduction](#quarter-turns) serve cosine. Add one
to the quarter index **after** reduction, preserving the
residual. This is exact even when adding π/2 to a floating-point
input would leave it unchanged. The same shift in the extrema
scan selects +1 at even multiples of π and −1 at odd ones.
For 0 < |x| ≤ 2⁻²⁷, use one and its predecessor since
0 ≤ 1−cos x ≤ x²/2 < 2⁻⁵³. At zero return exactly one.

Run `pixi run test-interval-cos` and `pixi run example-interval-cos`.
The [tests](../tests/test_interval_cos.mojo) check exact rational
brackets, sign changes across π/2, even symmetry, intervals spanning
almost a period and containment of one in sin² x + cos² x over
every finite exponent field. The [example](../examples/interval_cos.mojo)
models horizontal reach.

## Portability

These are scalar single-interval operations. Each endpoint can
select a different domain, scaling, quadrant or precision, and
128-bit products have serial carries. Padding inactive inputs
would require separate guards for all such paths. Compile-time
series coefficients and function choices share the integer
kernel without requiring a vector ISA.
