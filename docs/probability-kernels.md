# Incomplete integrals, quantiles and normal tails

Use the tail you know. For example, `gamma_q_inv(2, 1e-24)` gives
about 59.3624087717. At that threshold the lower probability rounds
to 1, but `gamma_tails(2, threshold).upper` retains the small tail.
Constructing `1 - 1e-24` first would lose it.

## Public operations

Import from `datastructures`. Arguments and scalar results use
`Float64`. A call returning both tails gives an owned `ProbabilityTails`
with `lower` and `upper` fields. No function retains or changes an input.

| Example | Call | Domain and result |
|---|---|---|
| [Incomplete gamma](../examples/incomplete_gamma.mojo) | `gamma_tails(a,x)`, `gamma_p(a,x)`, `gamma_q(a,x)` | a > 0, x ≥ 0. Both tails, lower P or upper Q. At zero they are (0,1). |
| | `gamma_p_inv(a,p)`, `gamma_q_inv(a,q)` | Shape a > 0. Return x where P = p or Q = q. For probabilities 0 and 1 return 0 and +∞ for P, +∞ and 0 for Q. |
| [Incomplete beta](../examples/incomplete_beta.mojo) | `beta_tails(a,b,x)`, `ibeta(a,b,x)`, `ibetac(a,b,x)` | a, b > 0, 0 ≤ x ≤ 1. Both tails, lower I or upper complement. At 0 return (0,1), at 1 return (1,0). |
| | `ibeta_inv(a,b,p)`, `ibetac_inv(a,b,q)` | Same positive shapes. Return x where I = p or 1−I = q. Endpoint answers are 0 and 1 in lower order, reversed in upper order. |
| [Inverse error functions](../examples/inverse_error.mojo) | `erf_inv(p)`, `erfc_inv(q)` | −1 ≤ p ≤ 1, 0 ≤ q ≤ 2. At the two endpoints return −∞ and +∞ for erf, +∞ and −∞ for erfc. Preserve the sign of a zero p. For q = 1 return zero. |
| [Owen's T](../examples/owens_t.mojo) | `owens_t(h,a)` | Any finite height and slope. Even in h and odd in a. At zero height return atan(a)/(2π), at zero slope return that signed zero. |

All supplied numbers must be finite. Gamma and beta inverse probabilities
are in [0,1]. An interior quantile can round to an endpoint and a tail can
round to zero. A rounded quantile need not reproduce the requested probability.
In particular, distributions concentrated within a few ulps can jump across
many probabilities in one representable step. These kernels approximate
real functions in binary64. The [accuracy panels](e-series/review-wave19.md)
state measured errors and the domains tested.

### Batches and errors

Pass one immutable span per argument, with equal lengths. All batch
operations return independent lists in input order. Empty spans produce
an empty list. Input spans may overlap. The following calls accept
`width` 1 (default), 2, 4 or 8 at compile time.

- `gamma_tails_many[width](a,x)` and `beta_tails_many[width](a,b,x)`
  return pairs of tails.
- `gamma_inverse_many[width,upper](a,p)` and
  `beta_inverse_many[width,upper](a,b,p)` return quantiles. The default
  `upper=False` uses lower probabilities. With `True` supply Q or 1−I
  directly.
- `erf_inv_many[width](p)`, `erfc_inv_many[width](q)` and
  `owens_t_many[width](h,a)` take their scalar arguments as spans.

`SpecialFunctionError` reports `length_mismatch()` before value checks.
A pair output too large for the signed byte count raises `overflow` at
the first excess index. Each group checks its arguments before evaluating.
The earliest invalid lane raises `nonfinite_argument(i)` for a nonfinite
input or `domain(i)` for a finite input outside the interval. A gamma
or beta iteration reaching its bound raises `convergence_failure(i)`.
Indices are relative to the supplied spans, starting at zero. Scalar calls
use index zero. No partial result escapes.

The group traversal follows the prefix invariant of CLRS, fourth edition
section 2.1. Completed groups cover exactly the prefix of the result. The final
group replicates the first remaining input into unused lanes, so those
lanes cannot introduce an unrelated error or read beyond a span. The last
store writes only the live suffix. Each group works on independent points,
while a converged fraction or inverse can keep its own result as other
lanes finish. Consequently a mixed group may pay for several algorithms.

## Direct evaluation

P(a,x) integrates t^(a−1) exp(−t)/Γ(a) from 0 to x. I_x(a,b)
integrates t^(a−1)(1−t)^(b−1)/B(a,b) over the same interval.
The upper integrals run from x to infinity and to 1 respectively.
`_TailLaw` specializes a common evaluator and inverse solver. The
evaluation stores the log of a directly computed tail, its orientation
and the log density times the derivative of the transformed coordinate's
inverse. Use `expm1` near a log probability of zero. For large negative
exponents the [gamma family](gamma-functions.md) exponential helper
splits the argument to allow subnormal output.

### Gamma

- For a ≤ 1 and x ≤ 1 integrate the alternating series for exp(−t).
  Keep log(P)/a separate when Q is proportional to a. Shifting the
  gamma argument by a retained displacement preserves log Γ(1+a)
  even when 1+a rounds to 1.
- Otherwise, on the lower side sum the positive series with successive
  ratio x/(a+j) using compensated lane totals. On the upper side
  evaluate the continued fraction with initial denominator x−a+1,
  numerator j(a−j) and a denominator increment of 2. Track consecutive
  small changes of the reciprocal. The scaled density uses the same
  centering as the [inference tails](inference.md).
- For a ≥ 512 and |d| ≤ 1/4, d = (x−a)/a, switch to a Gaussian
  coordinate t with the sign of d and t²/2 = d−log(1+d). Reuse the
  [Poisson](distributions.md) inverse-series Jacobian. Since d′(t)
  equals t+t/d, the constant-stripped correction starts with
  C₀(t) = 1/d−1/t. Integration by parts gives
  Cₖ₊₁(t) = Cₖ′(t)/t−Cₖ′(0)/d. The pole cancels in the coefficient
  recurrence. Generate six degree-16 polynomials at compile time,
  evaluate in t and 1/a, and combine with a Gaussian tail at
  |t|√a. Above eight standard deviations use the Mills ratio.

### Beta

Compute a(1−x)−bx using the smaller coordinate and a product residual.
Orient the fraction by comparing this difference with 2x−1, which avoids
forming a+b. With either shape below 8 use a shifted log gamma ratio
for the normalizer. Otherwise expand the log density around the mean
using log(1+r)−r for each relative coordinate displacement r. The
opposite linear terms cancel analytically.

For an oriented first shape at most 1, integrate the binomial series
for (1−t)^(b−1). Keep the first shape separate to retain a small
complement. For larger ordinary shapes evaluate the beta continued
fraction. When both shapes are at least 10⁶, integrate away from x
in the logit coordinate in units of √(1/a+1/b). Generate the local
log density expansion from g′ = g(1−g) for the logistic function g,
then use the existing 32-point Gauss rule over the significant range.
The outer integration limit shrinks as the outward slope increases.

## Inversion and bounds

Solve for the smaller probability, retaining any supplied upper tail.
Gamma uses log x. Beta uses log(x/(1−x)) and, where needed, a midpoint
evaluation and reflection to recover the smaller coordinate. Unit shapes
have direct formulas. In particular with a = 1 compute
−expm1(log(q)/b) near x = 0, even for moderate q. A large b can make
the ordinary power round to one.

For a log tail residual f, start with s = f/f′. Let L be the log
absolute derivative of the unlogged tail in the transformed coordinate.
Its derivative is a−x for gamma and a(1−x)−bx for beta. Since
f″/f′ = L′−f′, the Halley correction divides s by
1−(L′s−f)/2. Use that divisor only in [1/2,3/2]. Cache the
shape-dependent terms for every pass. A step is usable only if the
updated coordinate lies inside the retained bracket. Gaussian and
endpoint power estimates choose the starting point.

Monotonicity decides which endpoint to move. For gamma an upper bound
2a+2048 follows by applying Markov's inequality to exp(X/2), whose
expectation is 2ᵃ. The resulting upper-tail bound is below a positive
binary64 quantum. Cap the search at the largest finite value. Beta
searches [0,1/2] after orientation. Every eighth unsuccessful pass, or
an unusable proposal, bisects the unsigned bit patterns of the endpoints.
Their order is numeric order for nonnegative binary64 values. Each such
split at least halves the integer gap up to rounding. At most 63 splits
suffice to reach consecutive numbers. Stop at a zero residual, an
unchanged coordinate, adjacent endpoints or a transformed correction of
magnitude at most 2⁻⁴⁹. Clamp the final small correction to the bracket.
At the first positive subnormal compare the lower-tail power law at
half that quantum to decide whether to return zero.

Each scalar evaluation uses constant auxiliary space. Gamma uses at
most 4,096 terms in a series or fraction. Beta uses at most 256 series
terms or 8,192 fraction steps. An inverse permits 512 evaluations plus
a possible beta midpoint. These caps bound the work and permit an
explicit failure. They do not certify a uniform error bound. At fixed
caps the batches use O(n+1) time, O(n) output and O(width) scratch.

## Normal integrals

For |p| ≤ 1/2 write y = erf⁻¹(p) = Σ aₖ p²ᵏ⁺¹. Since y′ = c exp(y²)
with c = √π/2, differentiating 1/y′ gives −2y. Integrate and multiply
by y′ to obtain a₀ = c and, for k ≥ 1,

    a[k] = c/(2k+1) Σ (2r+1) a[j] a[r] / (j+1),   j+r = k−1.

Compute 28 coefficients at compile time. They are positive, so the
tail at 1/2 is bounded by erf⁻¹(0.99)·(0.5/0.99)⁵⁷ < 3·10⁻¹⁷.
Use just cp for a group entirely below 10⁻⁸ in magnitude. Otherwise
use [four independent Horner chains](transcendentals.md#polynomial-evaluation)
on p². For the remaining inputs solve for a positive normal coordinate z
in log erfc(z/√2), then restore the sign. Form
log(q)−log(2) directly. Even the smallest positive q remains available.
For z ≥ 8 compute the normal Mills ratio Φ(−z)/φ(z) by a 20-level
continued fraction. The pinned standard library supplies `erf` and
`erfc`, also used in the forward checks.

Owen's T is the integral from 0 to a of
exp(−h²(1+t²)/2)/(2π(1+t²)). First reduce signs by symmetry.
For a > 1 and p = Φ(−h), q = Φ(−ah), use
T(h,a)+T(ah,1/a) = (p+q)/2−pq. For a = 1 the answer is
p(1−p)/2. As a approaches infinity the answer tends to p/2.
At ha ≥ 8.5 use this limit. Under u = ht the multiplier
1/(1+(u/h)²) decreases with u. Thus the fraction of the full
integral beyond ha is at most 2Φ(−ha). Heights ≥ 39 round to zero.

For a and ha both at most 10⁻⁸, use a exp(−h²/2)/(2π).
Relative to its value at zero the integrand loses at most
t² + (ht)²/2. Integration bounds the relative loss from this shortcut
by (a²+(ha)²/2)/3. For the remaining reduced wedge, a ≤ 1.
Factor out exp(−h²/2)
and integrate on [0,1] with compensated Gauss–Legendre sums. Use 16
points when every active reduced ha ≤ 4 and 32 otherwise. A mixed
batch can consequently differ slightly from width one. The test
suite also integrates in angle coordinates. The two inverse error
functions and Owen's T all have bounded constant scalar work and space.
Their batch costs follow the same bounds as the incomplete integrals.
