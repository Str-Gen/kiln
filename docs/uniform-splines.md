# Uniform splines and vector curves

## E249 · Centered cardinal basis

[Source](../src/datastructures/cardinal_b_spline.mojo) · [Example](../examples/cardinal_b_spline.mojo) · [Tests](../tests/test_cardinal_b_spline.mojo)

`cardinal_b_spline[n, d](x)` evaluates the d-th derivative of the
centered unit-knot B-spline of degree n. The default d = 0 gives the
value. Use degrees 0 through 64 and derivatives 0, 1 or 2 with n ≥ 2
for the second derivative. These compile-time limits bound the work
array at 64 vectors. The result is zero for |x| > (n+1)/2.
For discontinuities use the average of the two limits.

* Degree zero is the indicator of the unit interval centered at zero,
  with value 1/2 at ±1/2. Its classical derivative vanishes away
  from those endpoints. Asking for a derivative there raises
  `SpecialFunctionError.domain`.
* The degree-one tent has derivative zero at the center, +1/2 at
  −1 and −1/2 at 1.
* The quadratic's second derivative is −2 for |x| < 1/2 and 1 for
  1/2 < |x| < 3/2. At the two radii it is −1/2 and 1/2 respectively.

`cardinal_b_spline_many[n, d, width](xs)` copies no inputs and
returns a fresh list of the corresponding length. Accept widths
1 (default), 2, 4 and 8. Empty input yields an empty list. A
nonfinite argument raises `SpecialFunctionError.nonfinite_argument`.
Errors carry the first offending position, zero for scalar input.
Neither call retains a reference or mutates any input.

### Evaluation and bounds

Bₙ is the convolution of n+1 centered unit boxes. Its derivative
is the difference Bₙ₋₁(x+1/2) − Bₙ₋₁(x−1/2), by differentiating
the sliding integral. Repeating gives the second difference.
Each convolution preserves symmetry, the unit integral and the
sum of all integer translates. That sum is one for the original
box including at jumps and zero after differentiation.

For n above two start with tents. In row j, entry k represents
Bⱼ(u) at u = |x| + k − (n−j)/2. The uniform Cox–de Boor recurrence
combines adjacent entries using weights ((j+1)/2 − u)/j and
((j+1)/2 + u)/j. The two arguments in row j−1 differ from u by
−1/2 and +1/2. Thus each left-to-right update preserves the
invariant with one fewer live entry, reaching d+1 entries in row
n−d. Apply d differences and reflect the odd derivative. The first
derivative at zero is set exactly. Roundoff can dominate a small
difference near a root, and a tiny tail can underflow to zero.

This recurrence uses O(1+n²) operations and O(1+n) local storage
per lane. Exterior scalar points take constant work. A batch of
m points uses O(1+m(1+n²)) worst-case work and O(width·(1+n))
scratch beyond the output. SIMD across points preserves each
lane's operation order. The pinned standard library has no spline
counterpart. Tests include independent truncated-power sums,
partition and parity identities, shifted subspans and tail widths.
