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
