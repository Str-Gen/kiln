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
