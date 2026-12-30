# Noncentral random draws

The [sampling policies](../src/datastructures/noncentral_sampling.mojo)
implement `RandomSampler` with `Float64` results.
Construct once in O(1), then call `sample(engine)` or
`sample_into(engine, output)` with a mutable word source.
No stream state, buffer or borrowed input survives a
call. Copying a policy preserves its parameters. Only
the engine and supplied output can change. A batch
writes in scalar order and does nothing for an empty
span. Failure may consume words. Only the successful
prefix stays written.

Each draw needs O(1) storage and expected O(1) work
assuming independent uniform engine words. Batches
take expected O(n) work and O(1) additional space.
The Poisson and gamma rejection stages have finite
retry limits and may raise
`DistributionError.convergence_failure`. As for the
central laws, finite word grids and floating rounding
limit accessible tail probabilities. An overflowing
ordinary result raises `result_too_large`.

## E337 · Noncentral chi-square

`NoncentralChiSquaredSampler(df, noncentrality=0)`
first requires finite df with a positive representable
half. The noncentrality λ is the **square** of the
shift length and must lie in [0,2⁴¹]. The two checks
raise `invalid_degrees` and `invalid_noncentrality`,
respectively.

Draw J from Poisson(λ/2), then sample a central
chi-square with df + 2J degrees. Averaging the
conditional moment generating function
(1−2t)^(−df/2−J) over J gives
(1−2t)^(−df/2) exp(λt/(1−2t)) for t < 1/2.
This describes the law for fractional degrees as
well. The count cap is the existing Poisson rate
limit applied to λ/2. When that rounded rate is
zero, including the smallest positive subnormal,
no words are consumed for J and the central draw
is reproduced exactly.

`sample` allows underflow to zero. `sample_log`
uses the same stream but evaluates the natural log
on the selected component directly, retaining small
draws that round to zero on the ordinary scale.
The log itself can reach negative infinity.

Run `pixi run test-noncentral-chi-squared-sampler`
for [stream and distribution checks](../tests/test_noncentral_chi_squared_sampler.mojo)
and `pixi run example-noncentral-chi-squared-sampler`
for a [biased sensor example](../examples/noncentral_chi_squared_sampler.mojo).

## E338 · Noncentral F

`NoncentralFSampler(df1, df2, noncentrality=0)`
checks the two degrees in order as in E337, then
the same λ range. Put a = df1/2 and b = df2/2.
Draw J as above, followed by independent unit-scale
gamma draws X with shape a+J and Y with shape b.
Return (X/a)/(Y/b). Doubling X and Y produces
the required chi-square components. The denominator
of X/a stays fixed at a since the statistic is
defined with the original degrees.

`sample` allows zero after underflow and raises on
overflow. `sample_log` returns the natural logarithm
from the same component draws, possibly infinite.
If a shape correction requires a power of an open
uniform, combine the adjustments before division on
the log scale. This preserves a finite ratio even
when both components have underflowed. With zero
Poisson rate both methods reproduce `FisherFSampler`.

Run `pixi run test-noncentral-f-sampler` for
[normalization and range checks](../tests/test_noncentral_f_sampler.mojo)
and `pixi run example-noncentral-f-sampler` to
[estimate a rejection probability](../examples/noncentral_f_sampler.mojo).

## E339 · Noncentral beta

`NoncentralBetaSampler(alpha, beta, noncentrality=0)`
checks the two finite positive shapes in order
(`invalid_shape`), then λ as in E337. Draw J, X and Y
as in E338 with a = alpha and b = beta. Conditional
on J the fraction X/(X+Y) has the beta law with
shapes a+J and b. Its mixture is the noncentral beta
with noncentral first component. Even the smallest
positive subnormal is accepted as a shape.

`sample_pair` returns the fraction and Y/(X+Y).
For r = min(X,Y)/max(X,Y), the larger share is
1/(1+r) and the smaller is r times that result.
The central split computes r by log differences
when a power correction is involved. Both values
lie in [0,1] and round separately. A tiny share
may survive even when its partner rounds to one.
`sample` returns the first value with identical word
consumption. A zero rate reproduces `BetaSampler`.

Run `pixi run test-noncentral-beta-sampler` for
[component checks and F identities](../tests/test_noncentral_beta_sampler.mojo)
and `pixi run example-noncentral-beta-sampler` for
[a signal split](../examples/noncentral_beta_sampler.mojo).

## E340 · Noncentral Student

`NoncentralTSampler(df, noncentrality=0)` checks the
degrees as in E337 and takes a finite **signed** shift
δ, raising `invalid_noncentrality` for other values.
`sample` draws a standard normal Z, adds δ and divides
by √(Y/df) for an independent central chi-square Y
with df degrees. The random denominator rescales
the shift too. At zero this reproduces
`StudentsTSampler`. For df < 0.25 it uses the log of
the denominator draw, so a rounded zero need not
discard a representable statistic.

`from_standard(z, chi_square)` applies the same formula
to supplied inputs in O(1). Check finite z
(`nonfinite_argument`), then positive finite Y
(`invalid_scale`). If the numerator overflows first,
halve the summands, multiply the result by 2√df and
divide by √Y using the existing wide multiply/divide
kernel. The root factors are representable throughout
the degree domain. For an extreme Y/df the central
transform uses a log ratio. Final overflow raises
`result_too_large`.

`from_standards[w=4](z, chi_square)` borrows two
spans. Require equal lengths (`length_mismatch`),
then transform in order. Return an independent owned
list, empty if the inputs are empty. Widths 1, 2, 4
and 8 use O(n) work and output space plus O(w)
scratch. Use direct lane division only for finite
shifted values and finite Y/df ≥ 10⁻³⁰⁰. Revisit
other groups and trailing elements through the scalar
API so failures retain their order. Neither transform
accesses an engine.

Run `pixi run test-noncentral-t-sampler` for
[shift, range and SIMD checks](../tests/test_noncentral_t_sampler.mojo)
and `pixi run example-noncentral-t-sampler` to
[replay supplied scenarios](../examples/noncentral_t_sampler.mojo).
