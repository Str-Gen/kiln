# Mean and sequence tests

Choose a test by the question and what is known about the observations.

| Question | Entry point | Example | Native tests |
|---|---|---|---|
| Is the mean consistent with a given value when the variance is estimated? | `one_sample_t_test` | [Student tests](../examples/student_test.mojo) | [Student](../tests/test_student_test.mojo) |
| Do two independent groups have equal means? | `two_sample_t_test` | [Welch and pooled](../examples/student_test.mojo) | [Policies](../tests/test_student_test.mojo) |
| Do differences within matched pairs average to zero? | `paired_t_test` | [Matched pairs](../examples/student_test.mojo) | [Differences](../tests/test_student_test.mojo) |
| Are the population variances known? | `one_sample_z_test`, `two_sample_z_test` | [Mean z tests](../examples/mean_z_test.mojo) | [Known variance](../tests/test_mean_z_test.mojo) |
| Do the directions above and below a threshold cluster or alternate? | `runs_test`, `median_runs_test` | [Sign changes](../examples/runs_test.mojo) | [Tied samples](../tests/test_runs_test.mojo) |
| Are autocorrelations through a specified lag jointly zero? | `ljung_box` | [Residuals](../examples/ljung_box.mojo) | [Lag products](../tests/test_ljung_box.mojo) |

All inputs are finite Float64 values. Sample functions borrow spans,
allow aliasing, preserve order and leave no references behind. Outputs
are independent values. Specify SIMD width 1 (default), 2, 4 or 8 as
a compile-time parameter on span calls, for example `ljung_box[4](r,8,2)`.
Complete loads require only Float64 alignment. The last incomplete group
uses scalar operations. Rounding can vary with width.

The reported `p_value` is a tail probability under the chosen null
model. It does not choose a cutoff. The mean tests accept an
`Alternative` of `two_sided` (default), `less` or `greater`. A positive
`statistic` means the sample mean exceeds the assumed mean or that the
first group exceeds the second. Directional tests use that orientation.
Both sequence tests use the alternatives specified below.

## Mean comparisons

### Student tests

`one_sample_t_test(data, assumed_mean=0, alternative=...)` requires
at least two observations and positive spread. The summary overload
takes `(mean, sample_variance, count, assumed_mean=0, alternative=...)`.
Use **unbiased** sample variance s² with denominator n−1. Subtract the
assumed mean, divide by s/√n and use n−1 degrees of freedom.
`paired_t_test(left, right, alternative=...)` applies the same test to
left-minus-right differences with a zero null. The spans must have
equal length and the differences must vary. If a subtraction overflows,
recompute all differences at half scale. That common factor cancels.

`two_sample_t_test(left, right, rule=WelchVariance(), alternative=...)`
uses at least two observations per group. One group can be constant. The
`SampleVarianceRule` trait accepts two sample variances in a common unit
followed by counts n and m. Its `estimate` returns standard error in that
unit and degrees of freedom. For a common rescaling by c > 0 the error
must scale by c and degrees of freedom must stay fixed. Both outputs
must be finite with positive error and at least one degree of freedom.
The [custom rule test](../tests/test_student_test.mojo) shows an
alternative using the smaller residual count.

- `WelchVariance` sets u = s₁²/n, v = s₂²/m and standard error
  √(u+v). For r = u/(u+v) and t = v/(u+v), use degrees of freedom
  1/(r²/(n−1)+t²/(m−1)). The fractions avoid squaring large variances.
- `PooledVariance` assumes equal population variances. It uses
  ν = n+m−2, pooled variance ((n−1)s₁²+(m−1)s₂²)/ν and standard
  error √(pooled variance × (1/n+1/m)).
- `AdaptiveVariance` selects Welch if either sample variance exceeds
  four times the other. Otherwise it pools. This reproduces the
  selection rule in the pinned Boost.Math header. The default chooses
  Welch independently of the data.

`StudentResult` includes the signed statistic, p-value and
`degrees_of_freedom` as a Float64. The usual one-sample and pooled
Student laws assume independent normal observations, applied to the
differences in the paired case. Welch uses an approximate reference law.

### Known population variances

`one_sample_z_test(data, variance, assumed_mean=0, alternative=...)`
also accepts `(mean, variance, count, assumed_mean=0, alternative=...)`.
`two_sample_z_test(left, right, left_variance, right_variance, alternative=...)`
tests equality of independent means. Require nonempty samples and
positive finite population variances, including for constant data.
The standard errors are √v/√n for one mean and the hypotenuse of the
two individual errors for independent means. Taking square roots before
division keeps subnormal variances usable. `MeanTestResult` includes
the signed statistic and the p-value from the standard normal law.
Calibration assumes normal sample means, exactly or by approximation.

### Scaling and cost

Let a be the midpoint of the sample extremes and r the larger distance
from a to an extreme. For nonconstant data subtract a **before** dividing
by r, so the normalized observations lie in [−1,1]. Compute their mean
with independent compensated sums, folding lane sums and corrections
in order. Retain the mean as a plus a normalized offset times r until
forming the contrast. This preserves a half-unit mean shift when the
whole shifted mean would round to its neighbor.

Student variance uses a second centered pass in the same units. For
two groups divide by the larger radius, scaling each variance by the
square of its radius ratio. The resulting t ratio has the original units
canceled. A constant group contributes zero variance. Signed results
can round to infinity when the standardized difference is out of range.
Such a statistic uses its limiting tail probability.

With **known** variance even a small error in the mean can be large
relative to the standard error. When either radius exceeds 1,024 standard
errors, sum products exactly in the fixed-size [product bins](../src/datastructures/_exact_products.mojo).
Use the numerator m Σx − n Σy for two groups. For one group take y as
the singleton null value. Split integer counts into two exactly
representable parts. Each input contributes at most two terms of less
than 2⁶⁰ per bin. A span of Float64 values has fewer than 2⁶⁰ elements,
so the signed 128-bit bins have room for both sums. After cancellation
normalize the sign, extract the top two base-2⁶⁰ digits, divide by nm and
the standard error, and restore the exponent in two steps. The numerator
is exact. The final division and standardization still round.

Summary calls take bounded work and constant space. One-sample span
calls take O(n) work and O(w) scratch for width w. Paired calls store
n differences, requiring O(n+w) space. Independent groups cost O(n+m)
work and O(w) scratch. The 72 product bins add constant space. Include
the cost of a custom rule separately. The Student tail iteration cap
is independent of n and m.

## Runs

`runs_test(data,threshold=0)` discards ties even when several whole
SIMD groups equal the threshold. `median_runs_test(data)` first finds
the [sample median](sample-statistics.md#c29--median-and-median-absolute-deviation)
on a copy. Both require at least two surviving observations. A run is
one maximal consecutive sequence of the same direction after ties
are removed. `RunsResult` records `above`, `below`, `runs`, a signed
standard score and an uncorrected two-sided normal probability.

Given a above and b below, the conditional null treats their order
as random with counts fixed. Put n = a+b and h = 2ab/n. Expected
runs are 1+h and variance is h(h−1)/(n−1). Products use Float64 to
avoid count overflow. For zero variance the only possible run count
gives score zero and p-value one. All ties leave insufficient data.
The normal approximation can be poor with small or imbalanced counts.

The SIMD scan packs valid observations and high directions into two
bit masks. Each doubling step extends a known direction into subsequent
ties with no known predecessor inside the preceding block. The prefix
still unresolved after log₂(w) steps inherits the previous group's
last direction. XOR with a one-bit shift counts transitions only at
observed positions. A synthetic opposite predecessor counts the first
run once. All-tie groups leave the carry unchanged. Time is O(n) and
scratch is O(w). The median variant adds O(n) work, a private n-value
copy and O(log(n+1)) selection stack.

## Autocorrelation

`ljung_box(data,lags=-1,fit_dof=0)` requires n ≥ 2 and a nonconstant
series. Use k = ceil(ln n) for the sentinel −1 or set k explicitly.
Require 0 ≤ fit_dof < k < n. Compute [sample autocorrelations](sample-statistics.md#c31--lagged-autocorrelation)
with the full-series denominator. Sum rᵢ²/(n−i) from i = 1 to k with
compensation and multiply by n(n+2). `LjungBoxResult` holds that
nonnegative `statistic`, `lags`, `degrees_of_freedom` = k−fit_dof
and the approximate upper chi-square `p_value`. The adjustment describes
the fitted model. The library never estimates its parameter count.
This diagnostic tests serial correlation and cannot establish independence.
The direct lag products take O(nk) work and O(n+k+w) temporary storage
including deviations and lag outputs.

## Probability kernels and failure behavior

Use `StatisticsError` for nonfinite observations or nulls, too few
observations, constant Student or autocorrelation inputs, mismatched
pair lengths, invalid variance, invalid rule output, lag and fit limits,
and bounded iteration failure. All checked errors leave the inputs
unchanged. No call substitutes a different distribution on failure.

- Normal tails share the [normal distribution](distributions.md)
  implementation. Apply a two-sided factor before final subnormal
  rounding in the extreme tail.
- For Student statistic t and degrees ν the two-sided probability is
  Iₓ(ν/2,1/2), x = ν/(ν+t²). Use the Cauchy formula for ν = 1. Otherwise
  form x and 1−x independently from |t|/√ν or its reciprocal. Use
  `log1p` in the beta prefactor. At a = ν/2 ≥ 32 use the odd inverse
  powers through a⁻⁹ of the Stirling difference for
  log Γ(a+1/2) − log Γ(a). Below this use the pinned `lgamma`.
  Evaluate the beta denominator on the better-conditioned side using
  the [two-lane continued fraction](continued-fractions.md) with at
  most 2,048 terms and relative change 10⁻¹⁵. Failure to meet this
  local stopping rule raises `convergence_failure`.
- For chi-square statistic Q set x = Q/2, a = df/2. For x < a sum the
  lower gamma series before complementing. Successive ratios x/(a+j)
  eventually fall below 1/2. Allow floor(df/2)+127 terms beyond the
  first, stopping below 10⁻¹⁷. For x ≥ a sum the upper recurrence
  backwards from x^(a−1)exp(−x)/Γ(a) with ratios (a−j)/x. Odd df adds
  the half-integer normal tail. The direct cases df = 1 and 2 need
  no recurrence. Logarithmic scaling and a series for log(1+d)−d
  near d = (x−a)/a = 0 reduce cancellation. Work is O(1+df).
- For exponents below −700 the regular Student and chi-square tails
  square an exponential at half the argument. This delays underflow
  to the last multiplication. Probabilities can still round to zero
  or one. Use the [accuracy panels](e-series/review-wave16.md) for
  tested domains and the [pinned comparisons](references.md#inference-panels)
  for behavior of the Boost z and Ljung–Box probabilities.

Run the paired test and example tasks for `student-test`, `mean-z-test`,
`runs-test` and `ljung-box`, for example `pixi run test-student-test`
and `pixi run example-student-test`.
