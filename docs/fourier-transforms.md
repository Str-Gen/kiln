# Fourier transforms

Use `ComplexFloat64` from `std.complex`. Choose a
compile-time width of 1, 2, 4 (default) or 8. The plan
owns its roots, convolution data and mutable workspace.
Move it or borrow it exclusively for a transform. Results
never point into it and remain valid across subsequent
calls. Use a separate plan per concurrent operation.

## E329 · Complex forward transform

Construct `FFTPlan[w](n)` once per input length. Require
1 ≤ n ≤ 2⁵³ and enough memory for the plan. Read n with
`len(plan)` in constant time. The negative-sign transform
places DC at zero and bin k at k, with no normalization.

```text
X[k] = sum over j=0,…,n−1 of x[j] exp(−2πijk/n)
```

| Call | Effect |
|---|---|
| `plan.forward(x)` | Borrow n complex samples and return an owned list of n bins. |
| `plan.forward_into(x, dst)` | Borrow x and write a disjoint mutable span of n bins. |
| `plan.forward_inplace(x)` | Replace a mutable span of n samples with its transform. |

A zero or unsupported plan length or a span size mismatch
raises `FFTError.length`. Every component must be finite
or the call raises `nonfinite_input`. Raise `overflow`
when rescaling a computed component gives a nonfinite
result. Check before writing the caller's buffer. A failed
transform leaves the plan reusable.

### Work and invariants

For n a power of two, use bit-reversed input followed
by radix-two butterflies, as in *Introduction to
Algorithms*, 3rd edition, chapter 30. A stage of half
length h joins the even and odd h-point transforms of
each group with the appropriate 2h-th roots. The groups
are disjoint, and the two outputs of each butterfly use
the same two old inputs. A vector spans independent
butterflies. The width-one path performs the same stages.

For other lengths use 2jk = j² + k² − (k−j)². Multiply
the input and result by exp(−πij²/n) at their respective
indices. Between them convolve with exp(πid²/n) for
signed lags d from 1−n to n−1. Use the smallest power
of two m ≥ 2n−1, so these lags are distinct modulo m.
Compute j² modulo 2n by odd differences. Store the padded
kernel's spectrum with a 1/m factor to cancel the gain
of the positive-sign transform. Clear all padding on
each call, including after an error.

For the internal convolutions, widths above one use
decimation in frequency on the way in. Descending stages
produce sums and root-weighted differences, separating
even from odd frequencies at each split. The resulting
frequency indices are bit-reversed. Pointwise products
commute with this common permutation. The ascending
inverse stages expect exactly that order, so neither
transform needs a separate permutation. Width one keeps
the ordinary input reversal in each transform. Public
frequency bins always appear in natural order.

For complex power-of-two lengths n ≥ 4, widths above
one also split on the way in and restore order while
writing the result. For 0 ≤ j < q = n/4 the reversal of
the low log₂n bits of j is a multiple of four. The four
indices j, j+2q, j+q, j+3q map to consecutive bins
starting at that multiple. The four streams cover the
entire array without extra permutation storage.

Radix-two plans take O(n) work to construct. Other plans
take O(n log(1+n)) for the kernel transform. Both require
O(n) storage since m < 4n. Each call uses O(n log(1+n))
work and constant extra space beyond the plan and output.

### Scaling

Above a peak component of 10¹⁵⁰ divide every input by
2⁵¹². For a nonzero peak below 10⁻¹⁵⁰ multiply by the
same power of two. Undo the scaling at output. Even
the largest scaled component is below 2⁵¹². Each
radix-two transform has at most 55 stages. A butterfly
increases the component bound by a factor of at most
three. The two data transforms, the precomputed kernel
and the complex products therefore have ample exponent
range. Accuracy is relative to the input scale. Small
terms can disappear in mixed-scale inputs, and a nearly
zero bin need not have small relative error. A rounded
answer near the overflow boundary can overflow.

Run `pixi run test-fft-plan` for [direct sums and
energy checks](../tests/test_fft_plan.mojo) and
`pixi run example-fft-plan` for [peak detection](../examples/fft_plan.mojo).

## E330 · Normalized inverse

Use the same plan and complex lengths. `inverse(x)`
returns a new list, `inverse_into(x, dst)` writes into
disjoint storage and `inverse_inplace(x)` replaces the
spectrum. Each call checks length, finite inputs and
finite output before any write to caller data. The
errors, ownership and asymptotic bounds are the same
as for the forward transform.

Apply the forward transform to the conjugated spectrum,
conjugate the result and divide by n. The two conjugations
reverse the sign of the exponent. The sum of n powers of
an n-th root of unity is zero unless that root is one,
in which case it is n. This gives the inverse identity
in exact arithmetic. Combine the normalization with the
scale adjustment so the unnormalized answer need never
be represented at the original scale.

See [inverse tests](../tests/test_inverse_fft.mojo)
and [DC removal](../examples/inverse_fft.mojo), runnable
with `pixi run test-inverse-fft` and
`pixi run example-inverse-fft`.

## E331 · Real half spectra

Construct `RealFFTPlan[w](n)` with the same length and
width rules. A spectrum consists of `plan.bins()` complex
numbers, floor(n/2)+1. Preserve `len(plan)` as well. A
half spectrum alone cannot distinguish even and odd n.

* `forward(x)` borrows n finite real samples and returns
  a new list of complex bins 0 through floor(n/2).
  `forward_into(x, dst)` writes into a disjoint mutable
  complex span of exactly that size.
* `inverse(x)` borrows those bins and returns a new
  list of n normalized real samples. Use
  `inverse_into(x, dst)` for a disjoint output of n
  real samples. Require a zero imaginary part at DC and
  also at the Nyquist bin n/2 when n is even. Either
  sign of zero is valid. A violation raises
  `FFTError.spectrum` after size and finiteness checks.
* The same size, nonfinite and overflow errors as for
  complex transforms apply. Each call writes only on
  success and takes O(n log(1+n)) time. Construction
  has the same upper time bound and needs O(n) storage.
  No additional workspace beyond the plan and output
  is required to transform data.

For real sequences, the negative-frequency terms are
complex conjugates of their positive-frequency partners.
For odd n, compute the full transform and retain the
first half. Mirror the stored bins for the inverse.

For even n = 2h, pair consecutive samples into one
complex number and transform h pairs. The resulting
Z[k] is E[k] + iO[k] for the even and odd subsequences.
Let a = Z[k], b = conj(Z[h−k]), with indices modulo h.
Then a+b = 2E[k] and a−b = 2iO[k]. For W = exp(−2πik/n)
use the butterfly

```text
X[k]            = ((a+b) + (−iW)(a−b))/2
conj(X[h−k])    = ((a+b) − (−iW)(a−b))/2
```

The inverse uses the conjugate of −iW and a normalized
h-point inverse transform. Read each pair before replacing
it. At the self-paired midpoint both writes agree. The
real DC and Nyquist bins occupy the two components of
slot zero, the sum and difference of the two subsequence
totals. This accounts for all n real degrees of freedom.

Run `pixi run test-real-fft` for [both parities and
arbitrary spectra](../tests/test_real_fft.mojo) and
`pixi run example-real-fft` for [Nyquist filtering](../examples/real_fft.mojo).

## E332 · Real linear convolution

`linear_convolution[w](a, b)` borrows two real factors
and returns a new list. If either is empty the result
is empty, without inspecting the other. Otherwise the
output has L = len(a)+len(b)−1 coefficients, in ascending
order for polynomial multiplication. Limit L to 2⁵³.
Use O(1+L log(1+L)) time and O(1+L) storage.

For repeated work, `ConvolutionPlan[w](c)` takes O(c)
time and space to prepare for up to c output coefficients,
1 ≤ c ≤ 2⁵³. Read c with `capacity()` in constant time.
As with the transform plans, require enough memory
and use widths 1, 2, 4 (default) or 8.

* `apply(a, b)` returns a new list with the same rules.
  `apply_into(a, b, dst)` writes into disjoint storage
  of exactly the output length on success only.
* Calls exclusively borrow the plan and retain neither
  factor. Allow O(c log(1+c)) work in the worst case and
  constant space beyond the plan and output. A small
  product can still involve a capacity-sized transform.
* Raise `FFTError.length` for invalid capacity, an
  oversized product or a destination mismatch. Reject
  nonfinite inputs with `nonfinite_input` and nonfinite
  output coefficients with `overflow`.

For nonzero factors, divide each by a separate power
of two to put its peak in [1/2,1). This prevents the
larger signal from obscuring the other simply because of
its units. Pad both to the same power of two m ≥ c. Form
the complex signal a+ib from the scaled inputs. The
positive-sign unnormalized transform of the squared
spectrum gives m times its circular self-convolution by
orthogonality. Its imaginary part is 2m times the scaled
product. Padding prevents wraparound because i+j ≤ L−1.
Combine both binary exponents with the division by 2m
before restoring the result. Singletons use ordinary
multiplication and zero factors return exact zeros.
As with any floating FFT product, a small or cancelling
coefficient can be dominated by absolute rounding error.

Run `pixi run test-linear-convolution` for [direct
products, overflow and impulse checks](../tests/test_linear_convolution.mojo)
and `pixi run example-linear-convolution` for [polynomials](../examples/linear_convolution.mojo).
