# All real roots of cubics and quartics

[Public code](../src/datastructures/real_roots.mojo) ·
[Exact predicates](../src/datastructures/_root_dyadic.mojo) ·
[Example cubic](../examples/cubic_roots.mojo) ·
[Example quartic](../examples/quartic_roots.mojo)

Call `cubic_roots(a, b, c, d)` for ax³ + bx² + cx + d, or
`quartic_roots(a, b, c, d, e)` for ax⁴ + bx³ + cx² + dx + e.
Both return a fresh ascending `List[Float64]`. Coefficients are supplied
in **descending** degree order, following the corresponding Boost.Math
calls. The inputs are values and no caller storage is retained.

Treat each finite binary64 coefficient as exact. Drop leading zeros,
solve the remaining degree and include each real root according to its
multiplicity. Return an empty list for a nonzero constant or a polynomial
with no real roots. Round each root to nearest binary64 with ties to
even. Normalize zero to +0. Distinct roots can round to the same value.
For example, x²(x−1)² = 2⁻¹⁰⁷⁴ has four distinct roots. The two near
one both round to one.

| PolynomialRootError | Meaning |
|---|---|
| `nonfinite_coefficient` | At least one input is NaN or infinite |
| `zero_polynomial` | Every input is zero, so every real point is a root |
| `out_of_range` | At least one exact real root lies outside the closed finite binary64 range, even if it would round to an endpoint |

Errors return no partial list. The arithmetic assumes IEEE binary64 with
round-to-nearest and gradual underflow. The native tests and measurements
disable floating-point contraction. Do not enable unsafe reassociation
or flush subnormals to zero.

## Counting roots exactly

The standard polynomial interface supports different coefficient domains.
These two functions need exact signs at points between adjacent binary64
numbers. They use a private dyadic representation. Each value stores a
sign, a word exponent and a little-endian magnitude in base B = 2⁶⁴.
The decomposition reuses the finite-float splitter from
[exact products](../src/datastructures/_exact_products.mojo). Normalization
removes zero words at both ends. Addition uses signed 128-bit carries.
Each unsigned multiplication step accumulates a word product, the existing
word and one carry. The maximum is (B−1)² + 2(B−1) = B²−1.

Start the sequence with P and P′. Append the **negative** of the
remainder until division is exact or the divisor is constant. To avoid
rational division, cancel a leading term of R against Q by replacing R
with

`|lead(Q)| R − sign(lead(Q)) lead(R) x^(deg(R)−deg(Q)) Q`.

This multiplies the usual division step by a positive number. Negate the
final nonzero remainder once. The result has the sign required by the
Sturm recurrence. Degree drops on every cancellation.

Write V(x) for the number of sign changes in the sequence. Use one-sided
limits at zeros. For a single chain the decrease in V counts distinct
roots. Away from common factors, a zero of an interior member has neighbors
of opposite sign by the remainder identity, so crossing it leaves the
variation unchanged. At a root of P, dividing the chain by the common
gcd leaves a simple zero of its first term. The second term at that point
equals the derivative of the first times the original positive multiplicity.
Thus one sign change disappears. Multiplying all signs by the common
factor on either side preserves that count.

If division ends at a nonconstant gcd G, continue from that last member
with G′ and another chain. Every root of multiplicity m in P has
multiplicity m−1 in G. The adjacent chains share exactly their joining
member, so the variations add. The resulting single sequence has at
most d+1 members for degree d and counts all multiplicities. At either
infinity the leading coefficient and degree determine the sign. At a
finite zero take the first nonzero derivative and reverse the left sign
for odd derivative order.

## Isolating and rounding each rank

For any point x, `V(−∞) − V(x+)` counts roots at or below x. The left
limit instead counts roots strictly below it. Check the finite extremes
when necessary. If the leading coefficient's highest word is within 14
word positions of the largest coefficient, all coefficient ratios are
below B¹⁵. A root of magnitude above 1 + B¹⁵ is impossible because the
leading term would dominate the sum of all lower powers by the geometric
series bound. Otherwise use the exact one-sided counts at both endpoints.

Use the binary-search invariant from the search exercises in CLRS,
fourth edition, chapter 2. Map each finite float to an ordered UInt64 key,
using a single key for zero. For rank r the desired key is the smallest
whose right count exceeds r. On each iteration, retain the half containing
this first true predicate. After at most 64 iterations, the root lies
between that key's value and its immediate predecessor. The smallest
finite key is already settled by the range check. At their exact dyadic
midpoint compute **both** counts. Choose the upper value if the root is
larger, the lower if it is smaller, and the even key on an exact tie.
Key parity matches significand parity on both sides of zero.

`width` is 1 by default. Width 2 or 4 performs independent rank searches
in parallel. Inactive lanes begin with equal limits and issue no exact
fallbacks. An exact fallback and rounding depend only on the lane's own
point and rank. The [cubic](../tests/test_cubic_roots.mojo) and
[quartic](../tests/test_quartic_roots.mojo) tests require identical bits
at all widths.

## SIMD sign filter

Scale each sequence member by a positive power of B so that its largest
word is at exponent zero. Keep the two highest words per coefficient.
A gap of 16 or more means magnitude below 2⁻⁹⁶⁰, which can be discarded
in the filter. With larger coefficients the omitted tail contributes less
than B⁻¹ relative to the leading word. The two conversions to binary64,
a power-of-two shift and the rounded sum together incur less than 3u
relative error for u = 2⁻⁵³.

Evaluate at x when |x| ≤ 1. Otherwise evaluate the reversed coefficients
at 1/x and correct the sign for negative x and odd degree. This keeps
the argument within the unit interval. In the same loop estimate the sum
of absolute term magnitudes by Horner evaluation with absolute coefficients
and argument. Call the result N. Use the approximate sign only when

`abs(value) > 2^-48 N + 2^-930`.

Here is a conservative error budget. The rounded reciprocal has relative
error at most 4u, even for the reciprocal of the largest finite value.
Every term passes through at most four reciprocal factors and eight
rounded Horner operations. Including the coefficient conversion, the
relative error factors are bounded by (1+3u)(1+4u)⁴(1+u)⁸−1 < 28u.
The corresponding lower bound follows with the signs of u reversed.
Summing absolute errors handles cancellation. Rounding the nonnegative
norm and final threshold still leaves margin within 32u = 2⁻⁴⁸.
Five discarded terms and the additive rounding errors of subnormal
intermediates are together below 2⁻⁹³⁰. All scaled coefficients have
magnitude at most 2⁶⁴, so an intermediate cannot overflow. When the
filter cannot prove a sign, evaluate the original polynomial at the
original point using exact dyadics.

## Cost and scope

With fixed d ≤ 4 and binary64 inputs, degree, operation counts and word
lengths are bounded. More explicitly, let L be the largest word length
of any aligned magnitude including intermediates. Each grade-school
product costs O(L²) and each sum O(L). Sequence construction uses at
most d remainder stages, each with at most d+1 cancellations touching
at most d+1 coefficients. Each sign scan uses O(d²) floating-point
operations across the SIMD group. All-exact scans including repeated
derivatives cost O(d³L²) per active lane in the worst case. There are
at most 64 scans per group plus the endpoint and final midpoint checks.
The sequence uses O(d²L) words, with O(d) owned output values and
bounded vector scratch. Small input changes can change both fallback
counts and word lengths markedly.

The [Boost.Math panel](references.md#real-root-solver-panels) uses
matched finite, well-separated real roots. See [wave 10](e-series/review-wave10.md)
for the cost of the stronger rounding and multiplicity contract.
