# E149–E152 · Quotients, bits and square roots

[API](../big-integer.md#quotients-and-remainders) · [Comparison](../references.md#boostmultiprecision-integer-arithmetic) · [Driver](../../benchmarks/big_division.mojo)

## Division

This section describes long division, still used for short operands.
Long ones now divide recursively, so the timings below, on short operands, still apply.

A one-word divisor carries a remainder through the digits, high
to low. For longer divisors shift both magnitudes until the top
divisor bit is set. Each new partial dividend is a previous
remainder times 2³² plus the next digit. Its quotient fits one
word. Skip an evident zero. Otherwise divide the leading pair
of digits by the leading divisor word, capping at 2³²−1. This
overestimates by at most two because the leading divisor word
is at least half the base. Check a further digit, decreasing
the estimate until the leading three dividend digits can cover
the product of the estimate and the leading two divisor digits.
The omitted divisor tail contributes less than one divisor at
this point. A full subtraction with a final borrow therefore
needs one decrement and one restoration. Unshift the final
remainder. The estimate and borrow dependencies are sequential.

Signs are applied to the truncated pair first. When a nonzero
remainder and divisor have different signs, subtract one from
the quotient and add the divisor to the remainder for floor
division. Arithmetic right shift of a negative value adds one
to the shifted magnitude if any discarded bit was set. Binary
bitwise operations leave one extra sign word to represent
a possible high carry when converting back to a magnitude.

## Square root

Use decreasing Newton iterates in `UInt128` through four words.
For larger x split x = AB² + DB + E with B = 2^(32⌊bits(x)/128⌋)
and 0 ≤ D,E < B. Recursively write A = s² + r with 0 ≤ r ≤ 2s.
The split gives 2s ≥ B. Divide rB + D by 2s, obtaining q ≤ B
and 0 ≤ v < 2s. Then t = sB + q satisfies

    x − t² = vB + E − q².

The right side is below 2t + 1 and at least −q². Since q² ≤
B² ≤ 2sB and q=0 cannot overshoot, a negative residual needs
exactly one decrement of t and addition of 2t − 1 to the residual.
One roughly half-sized recursive call plus division and squaring
costs O(1+n²) time below the recursive cutoffs, then O(M(n) log n)
for multiplication cost M. Storage is O(1+n).

## Checks and timings

Compare directly with machine arithmetic over 9,168 signed pairs.
Exercise the quotient restoration branch, signed minima, partially
discarded words, sign extension, neighboring squares and powers
of two. The separate `cpp_int` panel matched 8,192 rows, reaching
10,256 bits before shifting.

Use the [previous wave's configuration](review-wave37.md#measurements),
7 through 1,027 bytes of the same stream and a divisor from the
first half, also tested in reverse byte order. Time division of
the negative input, shift right by 37, XOR with the prefix and
root with residual of the magnitude. Observe both parts of each
pair. All 1,260 checksums agreed. Values are median ± median
absolute deviation in ns at 1,027 bytes.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Prefix divisor | 13,506 ± 6 | 654 ± 11 | 213 ± 2 |
| Reversed prefix | 13,940 ± 11 | 13,938 ± 30 | 8,490 ± 16 |
| Arithmetic shift | 191 ± 1 | 133 ± 1 | 57 ± 1 |
| XOR | 395 ± 7 | 243 ± 2 | 121 ± 1 |
| Root with residual | 170,287 ± 66 | 8,132 ± 33 | 5,521 ± 39 |

Skipping zero quotient digits helps the shared prefix. The
reversed prefix shows the cost of dense long division. The root
split replaces repeated full-length Newton divisions. Even at
seven bytes the word-sized base case brought 392 ns to 46 ns
against Boost's 31 ns. Executable text measured 73,228 bytes.

## Integration

Eight focused tasks took 4.6 seconds on four workers. Eight
package clients took 4.4 seconds on five. Formatting left 1,418
files unchanged. The package measured 5,459,390 bytes. The lock
stayed unchanged.

All 830 tasks passed in 324.7 seconds with seven workers. The
416 test runners reported 2,020 passing cases and three successful
standalone runners. All 414 examples passed. Generic x86-64 passed
the 12 focused tests. The eight clients and benchmark compiled for
generic AArch64 without execution. Intel and Arm execution are pending.
