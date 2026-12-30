# Circular transforms

Use real binary64 samples. The plans own all roots and
scratch. Borrow a plan exclusively for one call at a time.
Results stay valid after the next call. Use widths 1, 2,
4 (default) or 8, and provide sufficient memory.

## E369 · Periodic convolution

Use `circular_convolution[w](a, b)` on equal-length
signals. Two empty inputs give a fresh empty list. For
repeated products, `CircularPlan[w](n)` requires
1 ≤ n ≤ 2⁵², takes O(n) time and storage, and reports
n through `len(plan)` in O(1).

* `plan.convolve(a, b)` returns a new list of n sums.
  Entry k is the sum of a[j] b[(k−j) mod n] over the
  whole period j = 0,…,n−1.
* `plan.convolve_into(a, b, dst)` instead fills a disjoint
  destination of length n. Each input must have length n.
  The two read-only spans may coincide.
* Raise `FFTError.length` for invalid lengths,
  `nonfinite_input` for any nonfinite sample and
  `overflow` on a nonfinite computed answer. Writes
  to a caller's buffer happen only on success. A failed
  call leaves the plan reusable.

For dyadic periods use the packed square from
[linear convolution](fourier-transforms.md#e332--real-linear-convolution)
directly at length n. The inverse already identifies
indices modulo n. Otherwise pad to the next power of
two covering 2n−1. Every contributing pair with sum
congruent to k has sum k or k+n since the largest sum
is 2n−2. Fold these terms together before undoing the
independent binary scales. No index above 2n−2
contributes. A computed zero can have roundoff on the
scale of the product of the input norms.

Each nonempty operation uses O(n log(1+n)) time and
constant workspace beyond the plan and output. One-shot
calls also allocate the plan. Empty inputs take O(1).
See the [periodic smoother](../examples/circular_convolution.mojo)
and [direct sums](../tests/test_circular_convolution.mojo).

## E370 · Circular cross-correlation

`circular_correlation[w](a, b)`, `plan.correlate(a, b)`
and `plan.correlate_into(a, b, dst)` use the E369 lengths,
ownership, errors and costs. The unnormalized sum at
lag k is a[j] b[(j+k) mod n] summed over one period.
A copy of a delayed by k samples in b therefore aligns
at k. Replacing a[j] by a[(−j) mod n] in the convolution
gives exactly this sum by the substitution i = −j mod n.
Perform the reversal while loading the scaled input.
Lag zero stays at index zero.

See the [delay estimate](../examples/circular_correlation.mojo)
and [sign and symmetry tests](../tests/test_circular_correlation.mojo).

## E371 · Linear cross-correlation

Call `linear_correlation[w](a, b)` for a new list or
reuse a [ConvolutionPlan](fourier-transforms.md#e332--real-linear-convolution)
of capacity c. Use `plan.correlate(a, b)` for an owned
list or `plan.correlate_into(a, b, dst)` for a disjoint
mutable span of exactly the output size. Either empty
factor gives empty without inspecting the other. For n
and m nonempty samples require L = n+m−1 ≤ 2⁵³ and
L ≤ c for a prepared plan. The same length, finite-data
and overflow errors as E369 apply, including atomic
writes and reusable scratch.

At index i store the sum of a[j] b[j+k] over valid pairs
for lag k = i−(n−1), from 1−n to m−1. Reversing the
first input at load time makes its j-th sample land at
n−1−j. Adding the corresponding index j+k gives exactly
i. Padding to at least L excludes periodic wraparound.
Single samples use direct products in this same order.

Use O(1+L log(1+L)) time and O(1+L) storage for one
call. The reusable plan takes O(c) time and space to
prepare. Each use costs at most O(c log(1+c)) time and
O(1) space beyond the plan and output. See the [template
match](../examples/linear_correlation.mojo) and [overlap
tests](../tests/test_linear_correlation.mojo).

## E372 · One-sided energy

`energy_spectrum[w](x)` returns a new list for n real
samples. Empty gives empty. For a fixed 1 ≤ n ≤ 2⁵³
reuse a [RealFFTPlan](fourier-transforms.md#e331--real-half-spectra).
`plan.energy(x)` returns a new list of floor(n/2)+1
values, and `plan.energy_into(x, dst)` fills that many
disjoint slots only after all checks pass. Use the same
size, finite-input and overflow errors as the forward
transform. Each call requires O(1+n log(1+n)) time,
O(1) scratch beyond the plan and output. A one-shot
call also allocates O(1+n) space for its plan.

For the unnormalized DFT X use |X[k]|²/n at DC and
at Nyquist when n is even. Use twice that quantity at
all other stored bins. The final stored bin at odd n
has a distinct conjugate. Pairing bins preserves the
full spectral sum. Orthogonality cancels cross terms
and gives n copies of each x[j]² before division, so
the result sums to the time-domain energy in exact
arithmetic. Each bin is checked separately. Summing
a list of finite energies can still overflow.

Multiply one factor by 1/n or 2/n before squaring to
avoid overflow from an unnormalized square. Expect
ordinary transform and product roundoff. Very small
components can underflow. See the [DC and Nyquist
example](../examples/energy_spectrum.mojo) and [full
DFT tests](../tests/test_energy_spectrum.mojo).

## Lane independence

Absolute maxima use independent lane maxima followed
by one maximum across lanes. Finiteness is checked
separately. For accepted samples this reduction is exact,
even when both signs of zero occur. Consecutive lanes
also rescale ordinary products and evaluate paired
energies. Each lane needs only the components of its
own bin. Extreme rescaling exponents retain the scalar
binary-scale helper. No load or store crosses a span
boundary. Complete groups may start at arbitrary sample
offsets and scalar code handles the final short group.
