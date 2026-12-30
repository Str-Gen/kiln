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

Width one always bins individual observations. For wider
updates, try complete blocks of 64 to 4,096 samples. Pick
a binary unit 2ᵉ from the first 32 magnitudes with
−1,000 ≤ e ≤ 1,000. Check every input for finiteness
and require every selected value divided by that unit to
be an integer of magnitude at most 2²⁰. Reject a nonzero
value scaled to zero. A nonzero integer result is normal
and power-of-two scaling into that range is exact. Any
partial sum is bounded by 2³² and the sum of squares by
2⁵², so each vector reduction is exact in any order.
Fold the sums into the same digit slots, adjusting
exponents by e and 2e before accumulation. This works
even when the unscaled sum exceeds binary64. On a
grid miss leave that block untouched and bin it and the
rest of the input individually. A short tail always
uses the individual path.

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

## E328 · Return levels and probabilities

All calls borrow the model and leave it unchanged. For
the upper side let y = x−u. For the lower side use y = u−x.
The generalized Pareto survival curve assigns unconditional
tail mass p exp(−h) to a level, with

```text
h = log1p(ξ y/β)/ξ      for ξ ≠ 0
h = y/β                 for ξ = 0
```

At negative shape, y ≥ −β/ξ is at or beyond the endpoint
and has probability zero. For ξ ≥ 0 the tail is unbounded.
A moment fit need not put every observation inside its
estimated support. Check the fit before extrapolating.

* `tail_probability(x)` returns mass beyond a level on the
  chosen side, including p at u and zero at the corresponding
  infinity. Reject NaN with `nonfinite_input` and the opposite
  side with `invalid_rule`.
* `tail_quantile(q)` takes an **unconditional one-sided
  probability** in [0,p], so small upper-tail values need
  no subtraction from one. Return u at p and the support
  endpoint at zero. Unbounded endpoints and out-of-range
  results give signed infinity.
* `return_level(T)` uses an expected recurrence period of
  T **observations**. Require T ≥ the binary64 value of
  1/p, mapping that finite boundary exactly to u and
  positive infinity to the endpoint. Neither independent
  observations nor units of calendar time are inferred.
  Reject invalid periods and probabilities, including NaN,
  with `invalid_probability`.
* `return_levels[w](periods)` owns the levels in input
  order. Empty gives empty. No partial result on failure.
  Choose width 1, 2, 4 (default) or 8. Use O(1+n) time and
  output space and O(1) scratch. Scalar calls use O(1)
  time and storage.

Invert the survival curve with h = log(p/q) or log(pT).
Use log1p on small differences, including the fused residual
of pT−1. Then y = β expm1(ξh)/ξ, with limit βh. For
|ξh| < 10⁻⁸ use h(1+ξh/2) for the factor before β, so even
underflow of ξh preserves the exponential limit. The next
relative term is at most about 1.7×10⁻¹⁷. Compute complete
groups together and retry exceptional groups individually.

Large positive exponents use a quarter exponent and two
squarings with separate binary scales. For a negative
shape and a cutoff that can cancel the endpoint, separate
the endpoint and its remaining gap for ξh < −0.5. In
coordinates increasing towards the tail, put a = −ξ and
compute ((β + au) − β exp(ξh))/a with two fused operations
when −400 ≤ ξh < −0.5, 10⁻¹⁰⁰ ≤ β ≤ 10¹⁰⁰ and both a
and |u| are at most 10¹⁰⁰. The first product is bounded
by 10²⁰⁰. The positive gap numerator exceeds 10⁻²⁷⁴
and a exceeds 0.5/745 for finite periods or positive
probabilities. These bounds permit ordinary vector
arithmetic. Outside this range use signed product bins
to retain the exact numerator of the endpoint and a
separate scaled gap. The probability calculation likewise
uses product bins for β+ξy near the boundary. The last
division and transcendental functions still round. Magnitudes
of ξh beyond 2,600 imply an infinite positive excess
or a negligible gap since the ratio of two positive
binary64 values is between 2⁻²⁰⁹⁸ and 2²⁰⁹⁸. Near a
finite bound, rounding x can strongly affect the recovered
probability even if the absolute error is small.

Run `pixi run test-return-level` for the
[limits and inverse checks](../tests/test_return_level.mojo)
and `pixi run example-return-level` for
[observation periods](../examples/return_level.mojo).
