# Periodic and finite-sample interpolation

Choose the boundary condition before constructing an interpolator.

| Model | Input sequence | At the next grid point after the last |
|---|---|---|
| [CardinalTrigonometric](../examples/cardinal_trigonometric.mojo) | One period, omitting a duplicated endpoint | Return to the first sample |
| [WhittakerShannon](../examples/whittaker_shannon.mojo) | Finite data, zero at other integer sample positions | Zero |

A finite sinc sum can be nonzero **between** exterior grid points.
There is no periodic wrap in that model. For varying measurement times,
see [nonuniform interpolation](shape-interpolation.md). To follow a path
in several coordinates, use [parametric curves](parametric-curves.md).

## Grid, ownership and errors

Pass a read-only Float64 span, origin a and positive spacing h to either
constructor. At least one finite sample is required. The represented grid
uses `Float64(i).fma(h, a)` for i from zero through n−1. For n ≥ 2 use the
same verified uniform axis as [cubic splines](interpolation.md). Require a
strict increase between finite addresses and a normalized address in
[i−1,i+1) for each i. This bounds the lookup correction. For periodic
data also require finite period T = nh.

Both constructors copy their inputs. Reuse, mutate or destroy the original
span after construction. `len(f)` returns n in O(1), and copying either
object costs O(n) time and storage. All queries borrow without mutation.
`value(t)` preserves the original sample bits at the supplied grid
addresses. `derivative(t)` is the first derivative with respect to t,
including the factor 1/h for the sinc series. The periodic interpolator
also has `derivative[2](t)`. One query costs O(n) time and O(1) scratch.

`values[width](times)` returns a fresh list in input order.
Use `derivatives[d, width](times)` for periodic data and
`derivatives[width](times)` for sinc. Default to the target Float64
width and d = 1. Supported widths are 1, 2, 4 and 8. Each full
scalar-aligned group carries independent queries. A short group is
padded with one of its valid arguments. Publish only requested results.
For q times allow O(1+qn) work, q outputs and O(width) scratch. An empty
span gives an empty list. A batch checks argument finiteness before
evaluation and never publishes partial output.

[InterpolationError](../src/datastructures/interpolation.mojo) distinguishes
`invalid_shape` for empty sample sets, `invalid_axis` for bad grids,
`nonfinite_data` for bad readings, `nonfinite_argument` for query inputs
and `arithmetic_failure` for nonfinite outputs or an unrepresentable
normalized sinc argument. Both functions can be evaluated outside the
sample interval. Large phases and near cancellation can limit numerical
accuracy. The implementation uses binary amplitude scaling for very small
and very large inputs. Underflow of an individual contribution can still
matter when the input spans many orders of magnitude.

## Periodic harmonics

`CardinalTrigonometric[fft_width]` accepts the same four widths for
construction, independently of query width. Its [real-input transform](../src/datastructures/_real_fft.mojo)
uses O(n log(1+n)) time and O(n) scratch. Retained coefficients and
samples occupy O(n) space. A constant sequence has no nonzero harmonics.
Remove the compensated mean before transforming other sequences.

For power-of-two lengths n ≥ 4, pack each pair as
`z[j] = v[2j] + i v[2j+1]`. One half-length FFT gives Z. Let
h=n/2. For 0<k<h/2 recover the even and odd spectra E and O as
the half sum and the difference divided by 2i of Z[k] and the
conjugate of Z[h−k]. Combine them with `W = exp(−πik/h)`.
The required outputs at k and h−k are E+WO and the conjugate of
E−WO. The real and imaginary parts of Z[0] give the DC and
Nyquist terms by sum and difference. At h/2 use the conjugate
of Z[h/2]. Lengths one and two use the direct complex transform.

For each power-of-two complex transform, permute into
bit-reversed order and combine pairs of
half transforms into successively doubled lengths. The h-th half length
uses the h roots of unity exp(−πij/h), stored contiguously by stage.
Generate the first quadrant of the largest stage, rotate it by
π/2 for the next quadrant and take every other root for each
earlier stage. Apply each root to the right half and write the sum and difference to
disjoint outputs. Full groups of butterflies operate in SIMD. Smaller
stages use the scalar path. The transform recurrence follows CLRS,
*Introduction to Algorithms*, fourth edition, Chapter 30.

For other lengths use Bluestein's identity 2jk = j² + k² − (j−k)².
Modulate sample j by exp(−πij²/n), convolve with exp(πij²/n) over
positive and negative lags, then apply the first modulation to output k.
For 0 ≤ k ≤ ⌊n/2⌋ and 0 ≤ j < n, the lag k−j runs from 1−n to
⌊n/2⌋. Choose the next power of two m ≥ n+⌊n/2⌋. The two lag
ranges occupy distinct residues modulo m. Two forward transforms and one inverse transform with
a final division by m yield the convolution. Compute j² modulo 2n with
successive odd differences to keep the phase bounded. Since m < 3n,
the same time and space bounds apply.

Write the interpolant at phase θ = 2π(t−a)/T as the mean plus the real
part of a polynomial in exp(iθ). Pair conjugate frequencies, scaling
their positive-frequency coefficients by 2/n. For even n the Nyquist
term is a single cosine with coefficient scaled by 1/n. Horner evaluation
shares the same phase across the harmonics. For derivative d multiply
harmonic k by (2πik/T)ᵈ. Restore the period and amplitude by exponents
when direct squaring of a period would overflow or underflow.

- `period()` returns T in O(1).
- `integral()` returns T times the mean in O(1).
- `squared_l2()` integrates the square over one period in O(n) with
  constant scratch. Orthogonality gives T times the squared mean plus
  T/2 times the sum of squared magnitudes of the paired coefficients,
  including the single Nyquist cosine.

The [tests](../tests/test_cardinal_trigonometric.mojo) use exact waves
and an independent Dirichlet interpolation kernel on odd, even, prime
and power-of-two lengths.

## Finite sinc series

`WhittakerShannon[Accumulator]` accepts a [SeriesAccumulator](series-summation.md).
The default `CompensatedSeries` keeps a Neumaier correction per lane.
`PlainSeries` provides ordinary accumulation. Construction takes O(n)
time and space. Store a second scaled copy with odd samples negated.
For x = (t−a)/h and z = x−j the desired basis at sample j is
sin(πz)/(πz), continued at z = 0 by 1. Its derivative in x is
(cos(πz) − sinc(z))/z, continued at zero by 0.

Reduce x to the nearest integer and signed remainder r in a half-cell.
Every sample then shares the same sine and cosine up to parity. Handle
the nearest sample separately so that the other reciprocals have
magnitude at most two. For |r| ≤ 1/4, the shared
[cardinal sine](transcendentals.md#cardinal-sine) kernel evaluates the
odd derivative polynomial through r²³ to avoid cancellation.
At an integer sample address, the other derivative terms have weight
(−1)ᵏ/k for nonzero integer offset k. Sum in input order and rescale to
physical time.

[Tests](../tests/test_whittaker_shannon.mojo) check direct sinc sums,
single pulses, knot derivatives, extreme scales and both summation
policies. See the [Boost.Math panels](references.md#parametric-and-cardinal-panels)
and the [wave review](e-series/review-wave14.md).
