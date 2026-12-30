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
