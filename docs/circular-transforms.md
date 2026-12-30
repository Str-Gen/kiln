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
