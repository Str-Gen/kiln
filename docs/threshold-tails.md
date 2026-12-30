# Threshold tails

Use `ThresholdTail[True](u)` or simply `ThresholdTail(u)`
for observations strictly greater than u. Use
`ThresholdTail[False](u)` for the lower side. Ties at
the threshold count as observations without being peaks.
The cutoff is fixed and finite. For a fixed number of
extreme observations see [TailStats](streaming-tails.md).

## E325 · Selection and frequency

The state owns its data and stores no references to input
samples. Copies are independent. Mutations reject invalid
input atomically with `StatisticsError`. Scalar calls and
merges take O(1) time and space for binary64 with at most
`Int.max` observations. Batch operations use widths 1, 2,
4 (default), 8 or 16. The direction is a type parameter.

| Operation | Contract |
|---|---|
| Constructor | Start empty. Reject a nonfinite threshold with `nonfinite_input`. |
| `threshold()` | Return the original cutoff u. |
| `count()`, `len(tail)` | Number n of observations and k of strict peaks respectively, both initially zero. |
| `rate()` | Return k/n rounded once. Raise `insufficient_samples` if n = 0. |
| `update(x)` | Count a finite x and test strict membership. |
| `update_all[w](xs)` | Borrow m finite values. O(1+m) work and O(1) scratch. Empty has no effect. |
| `select[w](xs)` | Return a new list of all j selected values from these m inputs, without changing history. Empty returns empty. O(1+m) work and O(1+j) output. |
| `merge(other)` | Combine histories. Reject unequal thresholds with `invalid_rule`. A matching empty state is an identity. Both types must have the same direction. |
| `reset()` | Clear history and keep u and the direction. |

Reject `count_overflow` before checking new values and
`nonfinite_input` for any nonfinite sample, even outside
the tail. Selection and updates use the same predicate
and visit routine. Test complete blocks for finiteness
and emit the selected lanes from the least significant
set bit up. The last partial block uses the scalar rule.
This visits each selected value once, in arrival order.
Even when k and n exceed 2⁵³, a wide integer ratio gives
one rounding of the exact frequency.

Run `pixi run test-threshold-tail` for
[prefix comparisons](../tests/test_threshold_tail.mojo)
and `pixi run example-threshold-tail` for
[a temperature stream](../examples/threshold_tail.mojo).

## E326 · Empirical moments

All three calls borrow the state. With no selected values
raise `insufficient_samples`. Round once to binary64,
including subnormal values and zero. Raise
`arithmetic_overflow` on a nonfinite result.

* `conditional_mean()` gives the mean of the k selected
  raw levels. A finite sample always has a finite mean.
* `mean_excess()` gives the mean of the positive distances
  from u in the chosen direction. Subtracting the cutoff
  from an already rounded conditional mean can lose this
  information.
* `excess_variance()` returns the population variance of
  those distances. Translation and reflection preserve
  variance. A singleton has zero variance.

Use the [summation bins](conditioning.md) for the signed
raw sum S and separate exact product bins for the sum of
squares Q. Each finite binary64 value is an integer times
2⁻¹⁰⁷⁴ and its square an integer times 2⁻²¹⁴⁸. Decompose
into base 2⁶⁰ digits, at most two per value and three
per square. Each digit slot accumulates fewer than 2⁶³
terms of magnitude below 2⁶⁰, leaving room for carries
in signed 128-bit slots. S needs at most 2,161 magnitude
bits and Q at most 4,259. Arrays of 37 and 72 slots
suffice, respectively. Merge by adding corresponding
slots. Order, grouping and vector width cannot change
these sums. Bulk updates work on a copy until success.

On a read remove common trailing zero slots, counting
twice the shift for Q. Use wide integers to form
E = |S−ku| and D = kQ−S². The requested ratios are
S/k, E/k and D/k² with their respective binary scales.
D is the sum of squared differences over unordered pairs,
so cancellation cannot make it negative. The bounded
integer scratch for these queries costs more than a
running floating estimate. In exchange, repeated values
have exactly zero variance and even a raw square larger
than the binary64 range is safe.

Run `pixi run test-mean-excess` for the
[exact moment checks](../tests/test_mean_excess.mojo)
and `pixi run example-mean-excess` for
[pooled shortfalls](../examples/mean_excess.mojo).

## E327 · Fit a generalized Pareto tail

`tail.fit()` returns an independent `ParetoTail[upper]`.
Require at least two peaks and at least two distinct
selected levels. Raise `insufficient_samples` or
`constant_sample` respectively. The model stores u and
the empirical rate p = k/n separately from its shape ξ
and conditional scale β. Use the same positive-distance
convention for shortfalls and exceedances.

Match the population moments of a generalized Pareto
excess distribution, whose mean and variance in the
finite-variance regime are β/(1−ξ) and
β²/((1−ξ)²(1−2ξ)). Substitution of E/k and D/k² gives

```text
ξ = (D − E²) / (2D)
β = E (D + E²) / (2kD)
```

Evaluate these fractions before rounding either parameter.
The exponent cancels in ξ and occurs once in β. A tiny
positive variance may round to zero on its own and still
produce a valid fit. Report `arithmetic_overflow` for a
nonfinite rounded parameter. Exact zero shape gives the
exponential limit. This is a population-moment estimator.
It provides no automatic choice of threshold or guarantee
that the selected levels follow a Pareto law.

Alternatively construct `ParetoTail[upper](u,p,ξ,β)`
directly. Require finite u, 0 < p ≤ 1, finite ξ and
finite positive β. Otherwise raise `nonfinite_input`,
`invalid_probability` or `invalid_fit`, in that order.
Directly supplied shapes may also describe laws without
finite variance. Access the four numbers by value with
`threshold()`, `rate()`, `shape()` and `scale()`.
All operations borrow their arguments without mutation
and use bounded time and space under the E326 limits.

Run `pixi run test-tail-fit` for the
[synthetic fits](../tests/test_tail_fit.mojo) and
`pixi run example-tail-fit` for a
[small sample](../examples/tail_fit.mojo).
