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

Evaluate the degree-26 Taylor sum in increasing powers. Multiply
the previous term magnitude by |r| and divide by the next degree,
rounding down in units. Alternate signs when r < 0. Each term
error is less than two units by induction since 0.35·2+1 < 2.
Once a term rounds to zero, subsequent computed terms stay zero.
The remainder is bounded by 2·0.35²⁷/27!, less than one unit.
Therefore 4,096 units on either side enclose the reduced
exponential. Apply 2ᵏ during final rounding.

Run `pixi run test-interval-exp` and `pixi run example-interval-exp`.
The [tests](../tests/test_interval_exp.mojo) include exact integer
Taylor bounds for both signs, monotonicity, the reduction constant,
second-order crossings and gradual underflow. The
[example](../examples/interval_exp.mojo) bounds exponential decay.
