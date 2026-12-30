# Sampling from existing probability laws

[Samplers](../src/datastructures/law_sampling.mojo) · [Stream contract](count-sampling.md#streams-and-failure)

These `RandomSampler` implementations own their parameters, return
Float64 and borrow a mutable `RandomWordEngine`. No global stream or
cache is involved. `sample(engine)` advances only that engine.
`sample_into(engine, output)` replaces the mutable span in order,
equivalent to repeated calls. Empty spans consume no words. A
failed draw can advance the stream. Earlier results stay written,
the failing element and suffix stay unchanged. No argument is
retained. Replay requires the same parameters, engine, state,
build and sequence of calls.

`random_bits` packs independent uniform source words, rejecting
excess outcomes to avoid bias. Each fixed-size request takes
expected constant work for a fixed engine and has no finite worst
case for arbitrary word streams. A power-of-two source needs a
fixed number of words. Counts below describe accepted bits.
The pinned standard library offers uniform and normal sources with
different floating formats and stream contracts. It has no matching
sampler for these laws.

## Open probability coordinates

For laws with infinite tails in both directions use a 52-bit integer
k and u = (k+1/2)2⁻⁵². All midpoints, including 2⁻⁵³ and 1−2⁻⁵³,
are exactly representable. This finite grid truncates both tails.
`from_unit(u)` accepts any strictly interior binary64 probability,
including values outside the midpoint grid. Other inputs give
`DistributionError.invalid_probability`. The draw must be finite,
otherwise the error is `result_too_large`.

`from_units[width](input)` transforms a borrowed span into a fresh
list, empty for an empty input. Widths 1 (default), 2, 4 and 8 keep
the coordinate order. Repeat the first valid memory location to
fill a partial block. Mask invalid coordinates before applying the
law kernel and report the first error in input order. Elementary
functions may round differently across widths. No draws occur in
a deterministic transform. A batch of n coordinates takes O(1+n)
worst-case time and result space with O(width) scratch.

## E253 · Laplace

[Example](../examples/laplace_sampler.mojo) · [Tests](../tests/test_laplace_sampler.mojo) · [Law](location-distributions.md)

`LaplaceSampler(location=0, scale=1)` checks finite location a then
finite positive scale b. It takes O(1) time and space to construct,
copy or transform a coordinate. A draw uses one open midpoint.
Invert the lower tail below 1/2 using a + b log(2u) and reflect
about a above the median. Both branches use the law's fused affine
transform. This follows by solving F(x) = exp((x−a)/b)/2 for x ≤ a
and using symmetry.

`from_exponential(magnitude, negative)` accepts a finite nonnegative
unit-rate exponential draw and a separate independent fair sign.
Subtract b times the magnitude when the sign is true, add otherwise.
The lower and upper tails each inherit half the exponential mass.
A nonfinite magnitude gives `nonfinite_argument` and a negative one
gives `invalid_shape`. This form also permits replay of a caller's
existing sign and magnitude data.

## E254 · Cauchy

[Example](../examples/cauchy_sampler.mojo) · [Tests](../tests/test_cauchy_sampler.mojo) · [Law](location-distributions.md)

`CauchySampler(location=0, scale=1)` checks finite median a then
finite positive scale b. It uses constant storage and constant
work per construction, copy or deterministic transformation.
`sample` uses one open midpoint. `from_unit` and `from_units`
use the shared open-coordinate rules. The inverse CDF is
a + b tan(π(u−1/2)). The law kernel switches to the reciprocal
tangent of the smaller tail for u outside the interquartile
interval to avoid losing the distance to the tangent's pole.
At the first and third quartiles the standard variate is exactly
−1 and +1. A Cauchy law has neither a finite mean nor a variance.
Tests check the median, quartiles and tails.

`from_normals(numerator, denominator)` forms a + bX/Y from two
independent standard normals. Their direction is uniform by
rotational symmetry. Reducing the angle modulo π gives the tangent
of a uniform angle on (−π/2,π/2), the same Cauchy law. Both inputs
must be finite (`nonfinite_argument`), and either zero sign in Y
gives `invalid_scale`. Round |bX/Y| directly via integer mantissas
before adding the location. If that magnitude overflows, combine
the separately scaled terms before checking for `result_too_large`.
The final translation can lose relative precision near cancellation.

## Lognormal

`LognormalSampler(location=0, scale=1)` checks the same finite
parameters as `LognormalDistribution`. The scale must be positive.
Both parameters describe the logarithm. If Z is standard normal,
X = exp(location + scale Z) has median exp(location) and mean
exp(location + scale²/2), by the normal moment generating function.

`from_standard(z)` accepts finite z (`nonfinite_argument` otherwise).
Compute the affine map with a fused multiply-add. Outside [−700,700]
split the exponent in half and square the result to preserve gradual
underflow and the top of the finite range. A draw can round to zero.
Overflow raises `result_too_large`. `from_standards[width](input)`
uses the same width, ownership, empty, cost and first-error rules
as the open-coordinate batches above. These transforms use no engine.

`sample` and `sample_pair` both consume one Box–Muller pair. Draw an
open 52-bit midpoint u and then a 53-bit multiple v of 2⁻⁵³ in [0,1).
Use radius √(−2 log u) and angle 2πv. With ideal independent uniform
inputs the polar area factor cancels the radius in the radial density,
giving the product of two standard normal densities. On this grid radii
are below nine. A single draw transforms only the cosine coordinate.
A pair transforms the cosine and sine in that order and returns a
tuple, or fails as a whole. Neither call retains the second normal.
`sample_into` still consumes one whole pair for each output element.
Construction, copy, scalar transforms and pair transforms use constant
time and space apart from the shared engine rules.

## Hyperexponential mixture

`HyperexponentialSampler(weights, rates)` borrows two equally long,
nonempty spans. All weights must be finite and nonnegative, with
at least one positive entry (`invalid_weights`). Every rate must be
finite and positive, even at zero weight (`invalid_rate`). After
the length check, validate weight then rate in each row. Reject
an unrepresentable table size with `result_too_large`. Retain
only the k positive phases in original order. Each record owns a
cumulative boundary, a rate and the zero-based **original** index.
Copies own independent storage.

* `phase(u)` accepts 0 ≤ u < 1 and selects the first cumulative
  weight strictly above u times the total, in exact arithmetic on
  the supplied binary64 values. An exact tie moves right, skipping
  all zero weights. For instance, the binary64 value nearest 1/3
  lies below it, so it selects index 0 with weights (1,2).
* `from_units(u,v)` selects by u then returns −log1p(−v)/rate for
  independent v in [0,1). Invalid coordinates in either operation
  give `invalid_probability`. Zero waits and underflow to zero are
  allowed. Report overflow as `result_too_large`.
* `sample_with_phase` returns the original index and waiting time.
  `sample` returns only the wait. Both consume two successive open
  52-bit midpoints, phase then time, even with one active phase or
  an overflowing wait. A positive interval with no grid midpoint
  cannot be sampled. For ideal independent uniforms, conditioning
  on index i gives survival exp(−rateᵢ x) for x ≥ 0. Weighting by
  the normalized phase masses recovers the mixture survival.

### Exact cuts

Remove the largest common power of two from the weights. If the
integer total fits through 2⁵³, divide exact binary64 operands and
use the sign of a fused residual to step up exactly when needed.
Otherwise accumulate integers with at most 2,098 + 63 bits and
round a scaled integer quotient toward positive infinity, retaining
both the guard bit and division remainder. A positive ratio below
the smallest subnormal rounds up to it. This reuses the ratio
kernel with a compile-time rounding choice. The ordinary rational
conversion still rounds to nearest, ties even.

Each stored end is the least binary64 value at least as large as
the true cut c. For representable u, u < end iff u < c. The ends
are nondecreasing and the last is exactly one. Binary search keeps
the first end greater than u inside the closed search interval.
Thus coincident rounded cuts are safe, including when a very small
mass straddles a representable coordinate.

With binary64 and machine-sized lengths the number of limbs per
sum and per quotient is bounded. Construction from n rows takes
O(n) worst-case work and O(1) temporary space beyond the O(k)
result. Copying takes O(k) time and space. Search takes O(1+log k)
work, optimal for ordered comparison with k reachable intervals.
All queries use O(1) scratch with no heap allocation. Engine work
is additional, as above. The integer `AliasSampler` requires
machine-sized integer weights and a different two-ticket interface.
