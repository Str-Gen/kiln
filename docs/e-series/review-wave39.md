# E153–E156 · Exact fractions

[API](../big-rational.md) · [Comparison](../references.md#boostmultiprecision-exact-fractions) · [Driver](../../benchmarks/big_rational.mojo)

## Reduction

Each operand owns two normalized `BigInt` values. With b = gu,
d = gv and g = gcd(b,d), the sum of a/b and c/d has numerator
av + cu over guv. This numerator is coprime to both u and v.
The last reduction therefore needs only gcd(av + cu,g).
The argument also works for subtraction. For products cancel
the two cross pairs before multiplying. For division invert the
second operand while keeping the denominator positive.

The initial Euclidean loop used full arbitrary-precision division
at each step. The final implementation groups steps using the
leading 62 bits of the larger operand and the corresponding
window of the smaller one. In units of the common cutoff, each
omitted fraction is in [0,1). A row (a,b) of the accumulated
integer transformation therefore has error bounded by |a|+|b|.
For a proposed quotient accept the new remainder only when
its whole error interval is nonnegative and strictly below the
divisor's interval. Otherwise stop and apply the certified rows.
If no step was certified, perform a full division.

A row norm is at most 2³¹−1, so a signed combination of two
32-bit digits plus its carry fits in 64 bits. Both new values
fit the old buffers and the digits are read before being
overwritten. The final two words use native unsigned Euclid.
The number of Euclidean steps is linear in bit length since
the larger value at least halves every two steps. The extra
quotient digits in full divisions sum to at most the initial
length by telescoping the size drops. Linear work per step
and per extra quotient digit gives a quadratic worst-case bound.
Each certification depends on its predecessor. The carry chain
also favors scalar evaluation.

## Rounding

For two exactly representable operands of at most 53 bits use
one native binary64 division. Otherwise, for numerator and
denominator bit-length difference h, divide with a net binary
scale of min(1074,53−h). A 54-bit quotient includes one guard
bit. A set guard and either a nonzero residual or an odd
retained integer require rounding up. With 53 bits or fewer,
compare twice the exact residual with the scaled divisor. A
tie rounds to the even integer. Capping the shift at 1074
means subnormals round directly on their final grid.

The separate panel matched all eight exact outputs for 8,192
rows. For each binary64 result express its magnitude and both
neighbors in units of 2⁻¹⁰⁷⁴, using 2¹⁰²⁴ for the successor
of the largest finite value. Cross-multiply to check that twice
the exact fraction lies between adjacent sums, including a tie
only for an even candidate. Check the sign separately. Apply just
the relevant bound at zero and infinity.

All 8,192 results passed the inequalities. There were 1,325
nonzero inputs yielding a subnormal or zero and 213 overflows.
Boost gave a different last bit in 386 tiny cases. For instance
5·2⁻¹⁰⁷⁵ + 2⁻¹²⁰⁰ lies just above the midpoint between two and
three subnormal units. Kiln gives three. Rounding a normalized
significand first can lose the last term and cause a second
rounding to two on the subnormal grid.

## Native checks

Check normalization against machine gcd and repeated full big
integer division, including consecutive Fibonacci numbers,
near-equal high words and large quotient digits. Check rational
identities and exact machine cross products, signed minima,
zero failures and cancellation of 8,194-bit factors. Check
4,096 finite binary64 round trips and 8,192 small integer pairs
against native division. Exercise midpoint neighbors, the
normal boundary, a carry to the next binade and overflow.
Two compile probes rejected mutation through an accessor and
a component reference used after moving its owner. A runtime
test verifies that replacement updates the referenced field.

## Measurements

Use the [integer configuration](review-wave37.md#measurements),
7, 65, 257 and 1,027 bytes from the E145 generator with seed
20261227 reset for each length and no pattern overrides. Import
a and b in opposite orders. Construct x = a/b and its inverse y.
Measure reduction, x+y, x plus the reciprocal of its reduced
denominator, x·y and binary64 conversion. Keep each result
observable. All 1,260 checksums matched across three builds and
three processes per build, two warmup and seven measured batches
each. Median ± median absolute deviation in ns at 1,027 bytes.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Reduce | 1,497,160 ± 6,340 | 55,709 ± 286 | 41,072 ± 25 |
| Add | 1,528,393 ± 1,167 | 88,263 ± 261 | 54,793 ± 61 |
| Shared denominator | 1,500,005 ± 2,173 | 55,950 ± 110 | 42,404 ± 65 |
| Product with reciprocal | 4,762 ± 10 | 280 ± 6 | 1,448 ± 11 |
| Convert to binary64 | 977 ± 4 | 891 ± 3 | 429 ± 1 |

Grouping Euclidean steps accounts for the large reduction gain.
Testing for identical magnitudes first helps exact cancellation.
At seven bytes reduction still cost 146 ns against Boost's 48 ns,
down from 1,256 ns. The final executable text measured 83,068 bytes.

## Integration

Eight focused tasks took 3.0 seconds on four workers. Eight
package clients took 7.1 seconds on five. Formatting left 1,429
files unchanged. The package measured 5,487,312 bytes. The lock
stayed unchanged.

The connection closed after the 800-task progress line of a run
overlapping an earlier build. Rechecking the archive digest,
source manifest and completed remote result logs confirmed all
838 tasks passed. The 420 runners covered 2,034 reported cases
and three standalone checks. All 418 examples passed. Generic
x86-64 passed the 14 focused tests. The eight clients and driver
compiled for generic Linux AArch64. Intel and Arm execution are
pending.
Documentation checks followed 638 relative links.
