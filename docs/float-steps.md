# Binary64 steps and differences

[Source](../src/datastructures/float_steps.mojo). Use IEEE binary64,
round-to-nearest-even, gradual underflow and `--fp-mode contract=off`.
Scalars take O(1) time and space. A `_many` call borrows its inputs
without mutation or retention, returns a fresh list in input order,
and accepts empty spans. For n elements it takes O(1+n) time and
result storage, with constant scratch at fixed compile-time width
(1 by default, also 2, 4 and 8). Spans only need element alignment.
Check equal lengths before element errors. A failure raises
`SpecialFunctionError` without exposing partial output. Element
indices are zero-based in the input span, or zero for a scalar.
Short final blocks repeat a live pair and discard the extra results.

## E237 · Signed movement

`float_advance(x, steps)` moves a finite value toward increasing
values for positive Int128 steps and decreasing values for negative
ones. Reject NaNs and infinities even for a zero jump. Raise overflow
for a destination past either finite endpoint. The two signed zeros
share a position. A zero jump preserves the original bits. Approaching
zero from below gives −0, from above +0. The step after either zero
has magnitude 2⁻¹⁰⁷⁴ and the direction's sign.
`float_advance_many(values, steps)` accepts a common Int128 shift
or one shift per value. See the [example](../examples/float_advance.mojo).

For a finite magnitude let m be its unsigned encoding. Adjacent
nonnegative magnitudes have consecutive encodings, including at the
subnormal and exponent boundaries. Use rank m on the positive side
and −m on the negative side. This preserves order with one common
zero. Let M = 0x7fefffffffffffff. Check each shift against
[−M−rank, M−rank] in signed 128-bit arithmetic before adding, so
even the most negative supplied jump is safe. Convert the resulting
rank back to magnitude and sign. Work is independent of jump length.

For a common shift d, intersect the finite interval with its
translation by −d once, using Int128 arithmetic. The intersection
is empty for |d| > 2M, including Int128.min. Otherwise its endpoints
are −M−min(0,d) and M−max(0,d). Every nonfinite encoding lies outside
the finite interval of ranks, so the first rejected lane can be
classified on demand. For accepted lanes r+d fits Int64. Adding
the low 64 bits as unsigned values therefore gives exactly the
two's complement representation even for |d| > Int64.max.

The [tests](../tests/test_float_advance.mojo) compare small movements
bit-for-bit with repeated pinned `std.math.nextafter`. The latter
accepts a direction value and moves by at most one position.

## E238 · Exact signed distance

`float_distance(a,b)` returns the signed Int128 count of steps from
finite a to finite b. Raise a nonfinite argument error for NaNs or
infinities. Widen each rank before subtracting. The maximum absolute
count 2M is less than 2⁶⁴ but exceeds Int64.max. Every finite
rank corresponds to exactly one numerical value, so the distance is
antisymmetric and additive. Advancing by this count recovers b up to
the sign of a zero. The two zeros are zero steps apart.

`float_distance_many(a,b)` returns a new list of Int128 values.
The spans may coincide. Reject unequal lengths, then reject output
payloads above Int.max bytes with overflow at the first unaddressable
index, then check elements in order. The [example](../examples/float_distance.mojo)
crosses the entire finite range. The [tests](../tests/test_float_distance.mojo)
count adjacent values directly with `std.math.nextafter` and use
power-of-two intervals as independent large distances. The pinned
stdlib does not provide a wide signed step count.

## E239 · Spacing at a magnitude

`float_spacing(x)` returns one unit in the last place at |x|.
This is the gap to the next larger magnitude, except that at the
largest finite magnitude we use the gap to its predecessor, 2⁹⁷¹.
Both zeros and every subnormal give 2⁻¹⁰⁷⁴. Reject infinities and
NaNs. [Example](../examples/float_spacing.mojo) and
[tests](../tests/test_float_spacing.mojo) include
`float_spacing_many(values)` and direct comparisons to pinned
`std.math.ulp`, which also handles nonfinite values.

For a normal input with biased exponent e the least significant
fraction bit has weight 2^(e−1023−52). Encode that power directly
using the biased exponent e−52 for e > 52. For smaller e the
answer is subnormal and has just fraction bit max(e−1,0) set.
This includes the normal to subnormal boundary without subtracting
nearby numbers or forming an infinite neighbor.

## E240 · Relative and epsilon differences

`relative_difference(a,b)` and `epsilon_difference(a,b)` give
symmetric nonnegative diagnostics. Apply these rules in order.

1. Any NaN gives the largest finite binary64 value M, including
   comparison with itself. Identical infinities give +0. Every other
   pair involving infinity gives M.
2. Nonzero arguments of opposite sign give M. Either sign of zero
   bypasses this test.
3. Clamp each magnitude from below at the smallest positive normal
   (2⁻¹⁰²²), obtaining A and B. Use |A−B|/min(A,B) for the relative
   difference. This equals the greater of the two relative errors
   since both denominators are positive. Round the subtraction and
   division separately in binary64 and saturate overflow at M.
4. For epsilon units multiply the rounded relative result by 2⁵²,
   saturating again at M. This is a fixed scaling by 1/ulp(1), so
   the answer generally differs from a count of representable steps.

Both `_many` forms require equal span lengths and permit coincident
inputs. All element bit patterns are accepted. Use the usual IEEE
nontrapping environment. These are diagnostics, not metrics. For
example, zero and a positive subnormal have difference zero.
The [example](../examples/relative_difference.mojo) illustrates
the units. The [tests](../tests/test_relative_difference.mojo)
include the overlap with pinned `std.math.isclose` for exactly
scaled comparisons. Its default tolerance uses the larger magnitude.
