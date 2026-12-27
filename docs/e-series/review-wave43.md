# E169–E172 · Decimal products and adjacency

[API](../decimal64.md#products-quotients-and-stepping) · [Comparison](../references.md#boostdecimal-products-and-adjacency) · [Driver](../../benchmarks/decimal_products.mojo)

## One rounding step

A product has at most 32 digits. A quotient needs at most 16
significant places and may need fewer at the low exponent bound.
Choose its final grid by counting digits in the two coefficients
and comparing their normalized magnitudes. Clamp to the low bound.
If the denominator needs more than 16 added zeros the exact result
is below half of one smallest unit. Otherwise the scaled numerator,
denominator and twice the remainder fit 33 digits. Divide once and
compare twice the remainder with the divisor, choosing the even
result on a tie. Trim added zeros only for an exact division.

To fuse a product and an addend, align the larger exponent to
the smaller when the shifted coefficient will fit 35 digits.
This covers severe cancellation. For a larger gap, keep 35
digits of the coarser term and truncate the other term at that
scale. The retained part of the finer term then has at most 31
digits. Even after subtraction there are more than 16 places.
A nonzero discarded tail can only decide how to round a tie.
For opposite signs borrow one unit before recording that tail.

Stepping starts at full precision. The neighbor closer to zero
at an exact decade lies on a finer grid, except when the minimum
exponent prevents further refinement. Negative steps follow by
symmetry. The two endpoints raise on an outward step.

## Checks

The native tests use independent integer products and fractions.
They include ties at the smallest quantum, cancellation after
an out-of-range product and tiny offsets on opposite sides of a
midpoint. Test consecutive steps, signed reflection, decades and
a subnormal with a short coefficient.

Every stored coefficient, exponent and error matched the separate
`cpp_int` model over 49,152 triples. Product, quotient and fused
values agreed with Boost.Decimal on the shared domain. Kiln raised
on all 89 zero divisors. There were 109 differences in each
direction for `nextafter`. In all 218 cases the input was subnormal
and adding or subtracting 10⁻³⁹⁸ in Boost itself gave a value
strictly between the input and Boost's step. For example, above
7 × 10⁻³⁸⁴ Kiln returns 700000000000001 × 10⁻³⁹⁸. Boost returned
71 × 10⁻³⁸⁵. Preserve the nearest representable result in Kiln.

## Measurements

Use the [wave 42 settings](review-wave42.md#measurements).
For index i start with a = 10¹⁵ + (93073i + 101) × 191 and
b = 10¹⁶ − 1 − 49071i. Negate a for even i. Scale a and b by
10⁻¹⁵ to get x and y. Set z to (884311 − i) × 10⁻⁶. Retain
each result and count negative answers. All 1,890 checksums
matched. Times are median ± median absolute deviation in ns at
4,099 elements.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| x × y | 40,551 ± 40 | 40,526 ± 15 | 36,916 ± 25 |
| x / y | 101,368 ± 3,781 | 56,746 ± 50 | 29,795 ± 26 |
| x / 8 | 91,779 ± 35 | 60,837 ± 120 | 40,512 ± 45 |
| Fused x × y + z | 66,431 ± 25 | 66,496 ± 110 | 57,672 ± 40 |
| Fused x × 1 + z | 23,976 ± 35 | 23,936 ± 15 | 68,759 ± 25 |
| Next greater x | 12,339 ± 5 | 12,349 ± 5 | 33,631 ± 101 |

The first quotient formed extra digits and passed them to the
general rounding path. Selecting the grid before dividing cut
the cost for both divisors. Boost still led for full products and
division. The scalar driver uses data-dependent scale adjustment
and division. Executable text measured 41,406 bytes.

## Integration

Eight focused tasks took 4.3 seconds on four workers. Eight package
clients took 4.1 seconds on five. Formatting left 1,469 files
unchanged. The package measured 5,540,831 bytes. The lock stayed
unchanged. All 870 tasks passed in 338.8 seconds on seven workers.
The 436 runners covered 2,080 reported cases and three standalone
checks, alongside 434 examples. Generic x86-64 passed the 10
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 666 relative links.
