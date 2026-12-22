# Numerical integration

See [the native module](../src/datastructures/quadrature.mojo),
[examples](../examples/quadrature.mojo) and [independent tests](../tests/test_quadrature.mojo).
Run `pixi run example-quadrature` and `pixi run test-quadrature`.
Use binary64 with gradual underflow, round to nearest with ties to
even, `--fp-mode contract=off` and explicit fused operations. The
pinned stdlib supplies scalar math and array operations. No
corresponding integration API was found in its math or algorithm
modules. All four scalar rules use bounded local storage. They retain
no references. `QuadratureError` reports invalid samples, arguments
and arithmetic failures.

The [driver](../benchmarks/quadrature.mojo) uses the [clean package
protocol](horizon.md#verification-method). Report median ns per
integral (MAD) on CPU 3 over seven batches after two warmup batches.
Prepare inputs outside timing. Check every fixture and consume each
result. Raw comparisons use the [separate executables](references.md#c41--sampled-trapezoids).
Conditioning and accuracy statements below concern the specified
domains. Timing checksums have lower precision than accuracy checks.

## C41 · Composite trapezoids

`composite_trapezoid(x, values)` borrows two equal-length finite
spans, which may alias. Neither changes, even on failure. Empty
and single-point paths give zero. Each panel integrates the affine
interpolant with its signed width. Equal abscissas permit jumps
with zero area. Descending and backtracking paths preserve orientation.

### Exact summation and rounding

For n≥2 expand each (xᵢ₊₁−xᵢ)(yᵢ+yᵢ₊₁). The diagonal terms
telescope, leaving twice the area as

    xₙ₋₁ yₙ₋₁ − x₀ y₀ + Σ (xᵢ₊₁ yᵢ − xᵢ yᵢ₊₁).

Each input is a signed integer below 2²⁰⁹⁸ in magnitude times
2⁻¹⁰⁷⁴. Accumulate the area in units of 2⁻²¹⁴⁹, accounting for
the division by two. Each product has at most 106 significand
bits. Place it in at most three consecutive base-2⁶⁰ digits,
taking the top piece from the unshifted product. With 2n<2⁶⁴
products, each signed 128-bit bin has magnitude below 2¹²⁴
before carrying. The incoming carry is below 2⁶⁵, still safe.
The total magnitude is below 2⁴²⁶⁰. Use 72 bins including a sign
bin, 1,152 bytes in all. Carry with arithmetic right shifts.
For a negative sum negate the digits and carry again. This gives
the exact nonnegative magnitude without cancellation loss.

Let b be the zero-based top bit of a nonzero magnitude. Reject
b>3172. Otherwise discard s=max(1075,b−52) low bits. This keeps
53 significant bits or the representable subnormal grid. Use the
highest discarded bit, lower sticky bits and parity to round the
remaining integer q. The binary64 magnitude encoding is
q+(s−1075)×2⁵², including a possible carry across an exponent
boundary. Reject an encoding reaching infinity. Apply the sign
last, with +0 for exact cancellation. This is a single final
rounding. The worst-case time is O(n+1) and scratch is O(1)
at fixed Float64 and Int widths.

### Checks

Integer path models exercise lengths 0…257, both directions, jumps
and nonmonotone paths. Test affine exactness and x² on [0,1] with
1 through 4,096 equal panels by powers of two. Summing the squares
gives trapezoid error 1/(6n²), quartered by doubling n. The checks
allow 10⁻¹⁶ absolute for the error and 4×10⁻¹⁶ for the ratio
identity after subtracting the rounded 1/3. Extreme cases cover
subnormal ties, cancellation of overflowing products, final overflow
and rounding halfway to adjacent normal values.

The 4,642 external results matched exactly on each host. The
15 paired timing groups compare with the Multiprecision adapter
for the same once-rounded answer. Clearing and normalizing bins
costs time even for a single panel. The adapter won on Intel
for the first two small paths. At 65,537 samples the fixed bins
had lower medians in all three modes on both CPUs. These figures
do not characterize the cost of adaptive integration.

| Fixture | Intel native | Intel adapter | AMD native | AMD adapter |
|---|---:|---:|---:|---:|
| Irregular 2 | 444 (0.54) | 307 (0.67) | 124 (0.059) | 356 (1.4) |
| Backtrack 2 | 323 (0.75) | 305 (0.1) | 86.5 (0.02) | 351 (1.1) |
| Cancellation 2 | 313 (0.47) | 424 (1.9) | 83.5 (0.041) | 491 (0.55) |
| Irregular 65,537 | 7.85e+05 (9.1e+02) | 2.96e+07 (2.6e+04) | 7.28e+05 (1.1e+03) | 1.58e+07 (2.2e+04) |
| Backtrack 65,537 | 7.9e+05 (5.5e+03) | 3.17e+07 (3.1e+04) | 7.28e+05 (2.5e+02) | 1.68e+07 (9.5e+03) |
| Cancellation 65,537 | 7.85e+05 (1.9e+03) | 2.49e+07 (2.4e+04) | 7.28e+05 (4.4e+02) | 1.34e+07 (1.4e+04) |

## C42 · Gauss–Legendre integration

`gauss_legendre[k](f, a, b)` accepts integer orders 1 through 16
at compile time. Require finite endpoints. Equal bounds return +0
without calling f. Otherwise take k samples in increasing coordinate
order on the sorted interval, then reverse the result sign for a>b.
Rounding can repeat points or reach an endpoint. Reject the first
nonfinite evaluation immediately and raise on final overflow.
The callback is borrowed only for the call. Its effects persist
on failure. There is no tolerance or automatic refinement.

In exact arithmetic let Pₖ be the Legendre polynomial normalized by
Pₖ(1)=1. Orthogonality to all lower degrees follows by integrating
Rodrigues' formula by parts k times, since (x²−1)ᵏ vanishes to
order k at both ends. This also forces k distinct interior sign
changes. Otherwise multiplying by the polynomial with those sign
changes would contradict orthogonality. Take these roots as nodes
and integrate their Lagrange basis for the weights. This integrates
all polynomials of degree less than k. Dividing a polynomial of
degree at most 2k−1 by Pₖ leaves a remainder below degree k and a
multiple of Pₖ that contributes zero both to the rule and to the
integral. The rule therefore integrates the full polynomial.

For a root z, the Legendre reproducing kernel through degree k−1 is

    K(x,z) = Σ (2j+1)Pⱼ(x)Pⱼ(z)/2
           = k Pₖ₋₁(z) Pₖ(x) / (2(x−z)).

The second equality telescopes by the three-term recurrence. Only
the constant term contributes to its integral, giving one. Divide
by K(z,z) to get the corresponding Lagrange basis. Using
k Pₖ₋₁(z)=(1−z²)P′ₖ(z) gives the weight
2/((1−z²)P′ₖ(z)²), positive at every root.

Generate a symmetric table at compile time. Start positive roots
at cos(π(i+3/4)/(k+1/2)), use eight Newton steps with the polynomial
recurrence and its derivative, and set an odd center to zero.
Compile-time work is O(k²), with 2k read-only Float64 coefficients.
Only the tested orders are exposed. A compile probe also rejected
orders 0 and 17. Runtime work is O(k) plus k callbacks with k local
sample values. Map from the nearer endpoint by fused multiplication,
halving both endpoints before subtraction if the width overflows.
Scale observations by their peak and compensate the weighted sum
and weight sum. Clamp the normalized mean to [−1,1] and restore
the peak and width. A widely separated scale or severe cancellation
can erase a small contribution.

Check every moment through degree 2k−1 on [−1,1] and [0,1] with
absolute budgets 6×10⁻¹⁵ and 5×10⁻¹⁵ for the coefficient and
evaluation rounding, including reversal and symmetry. Demonstrate
failure at degree 2k for k=1,2. Check callback counts and failure
at every position of the eight-point rule. For exponential timing
fixtures the degree 2k−1 Taylor remainder about the midpoint on an
interval of width w is bounded above by exp(b)(w/2)²ᵏ/(2k)!.
Multiply by 2w for the integral and positive-weight rule together,
then allow 2×10⁻¹⁴ for roundoff.

Both hosts passed all 2,592 [Boost comparisons](references.md#c42--gausslegendre-rules).
The largest absolute difference was below 2.67×10⁻¹⁵, with a maximum
scaled difference below 6.03×10⁻¹⁶. Median ns per integration
(MAD) for all eight groups follow the common seven-repeat protocol.
Boost was faster in each. The native timings include checks,
peak normalization and compensated sums.

| Fixture | Intel native | Intel Boost | AMD native | AMD Boost |
|---|---:|---:|---:|---:|
| Quadratic, 2 | 9.75 (0.00073) | 8.11 (0.012) | 12 (0.0043) | 9.75 (0.0092) |
| Exp, 2 | 18.6 (0.0079) | 12.5 (0.0039) | 22.9 (0.0086) | 14.2 (0.017) |
| Quadratic, 4 | 15.6 (0.0094) | 12.3 (0.0048) | 24 (0.0061) | 14.8 (0.024) |
| Exp, 4 | 33.1 (0.024) | 19.4 (0.014) | 45.5 (0.046) | 25.7 (0.033) |
| Quadratic, 8 | 32.5 (0.012) | 21.1 (0.0042) | 47.3 (0.14) | 29.5 (0.0049) |
| Exp, 8 | 58.1 (0.092) | 35.3 (0.021) | 87.9 (0.13) | 47.2 (0.34) |
| Quadratic, 16 | 58.6 (0.01) | 38.7 (0.0059) | 89 (0.019) | 50.3 (0.0054) |
| Exp, 16 | 99.2 (0.051) | 63.6 (0.0083) | 182 (0.063) | 83 (0.079) |
