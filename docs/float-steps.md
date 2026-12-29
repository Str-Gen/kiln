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
