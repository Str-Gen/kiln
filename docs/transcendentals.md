# Real special functions

Choose the branch of Lambert W according to the required solution
of w exp(w) = x. To integrate an attenuating exponential on a positive
half-line, use `expint_n`. Its order is an integer known at compile
time. The two sine ratios differ in their units.

| Scalar call | Batch call | Domain and result |
|---|---|---|
| `lambert_w0(x)` | `lambert_w0_many[w](xs)` | x ≥ c, real root w ≥ −1 |
| `lambert_wm1(x)` | `lambert_wm1_many[w](xs)` | c ≤ x < 0, real root w ≤ −1 |
| `expint_ei(x)` | `expint_ei_many[w](xs)` | x ≠ 0, real Ei, taking the principal value across zero |
| `expint_n[m](x)` | `expint_n_many[m,w](xs)` | x ≥ 0, ∫₁^∞ exp(−xt)t⁻ᵐ dt, with x > 0 required when m < 2 |
| `riemann_zeta[P](s)` | `riemann_zeta_many[w,P](xs)` | s ≠ 1, real continuation of Σ k⁻ˢ |
| `sinc(x)` | `sinc_many[w](xs)` | sin(πx)/(πx), continued by 1 at zero |
| `sinc_derivative(x)` | `sinc_derivative_many[w](xs)` | Derivative with respect to x of normalized sinc, 0 at zero |
| `sinc_radians(x)` | `sinc_radians_many[w](xs)` | sin(x)/x, continued by 1 at zero |

All inputs and results are `Float64`. The cutoff c is the closest
binary64 value to −1/e. Both branches return −1 at c by convention.
The principal branch preserves signed zero. Require 0 ≤ m ≤ 2³²−1.
At zero Eₘ returns 1/(m−1) for m ≥ 2. Zeta returns exactly zero
at each negative even integer. Its [summation policy](series-summation.md)
P defaults to `CompensatedSeries`. A policy must implement lane-wise
addition, with zero initial sum and carry and final result sum + carry.

Run the examples for [Lambert W](../examples/lambert_w.mojo),
[exponential integrals](../examples/exponential_integral.mojo),
[zeta](../examples/riemann_zeta.mojo) and [sine ratios](../examples/cardinal_sine.mojo)
with `pixi run example-lambert-w`, `pixi run example-exponential-integral`,
`pixi run example-riemann-zeta` and `pixi run example-cardinal-sine`.

## Inputs, errors and costs

Batch operations borrow a possibly offset immutable span without
retaining it. They return a new list in input order. Empty gives
empty. No input changes and no existing borrow is invalidated.
Choose width w = 1 (default), 2, 4 or 8. The kernel checks a full
group before writing it. A short last group repeats its first real
input in the unused lanes and stores only live results. The padding
therefore cannot cause an earlier failure. This is the processed-prefix
invariant from CLRS, fourth edition, chapter 2.

`SpecialFunctionError` carries the first failing position relative
to the span, zero for a scalar. At each position reject infinities and
NaNs with `nonfinite_argument`. Use `pole` at zero for W₋₁, Ei and
orders 0 and 1 of Eₘ, and at one for zeta. Use `domain` for other
out-of-domain arguments and `overflow` for an unrepresentable
magnitude. Underflow may produce a subnormal or signed zero.

The fixed polynomial degrees and bounded recurrences below give
constant scalar work and storage. For fixed-cost policies the batch
takes O(n+1) work, O(w) scratch and n output slots. For a mixed
group the kernel may evaluate several formulas on masked inputs.
The [validation budgets](references.md#real-special-function-panels)
cover the specified panels. The [wave review](e-series/review-wave20.md)
reports accuracy and throughput separately.

## Polynomial evaluation

The [shared evaluator](../src/datastructures/_special.mojo) places
coefficient k in chain k mod 4. Each chain is Horner evaluation in
x⁴, starting at its highest degree. If the four results are p₀…p₃,
return (p₀ + x p₁) + x²(p₂ + x p₃). Expanding gives the original
polynomial. Two levels of fused multiply-add join the chains. This
exposes instruction-level parallelism even at width one. Each SIMD
lane still represents an independent argument. Tables are computed
at compile time. No input-dependent table construction is needed.

## Lambert W

In [the implementation](../src/datastructures/lambert_w.mojo), near
the joining point x ≤ −0.32 set p = ±√(2(1+ex)), taking the negative
sign on W₋₁. Form 1+ex with two limbs of e and fused operations.
Roundoff in a single product can otherwise overwhelm the distance
to the join. The equation for u = 1+W becomes

    (1−p²/2) u du/dp = p(1−u),    u(0)=0, u′(0)=1.

Matching coefficients gives a regular 36-term expansion. On the
remaining principal interval x < 2, use the change of variable

    z = ex / (2 + ex + 2√(1+ex)),    x = 4z / (e(1−z)²).

Here |z| < 0.47. The equation z(1−z)(1+W) W′ = (1+z)W fixes a
52-term power series in z with first coefficient 4/e. For
|x| < 5·10⁻¹⁷ return x directly.

For the other ranges use m = |W| and σ = −1 for the lower branch
or +1 for the principal branch. Three Halley corrections solve
m + σ log(m) = σ log|x|. This avoids computing exp(W) for extreme
arguments, including the smallest negative subnormal. The seed uses
the right-hand side and its logarithm. See the [branch tests](../tests/test_lambert_w.mojo)
for neighbors of c, known values and scaled defining equations.

## Exponential integrals

For positive x the [Ei kernel](../src/datastructures/exponential_integral.mojo)
uses Euler's constant + log(x) + Σ xᵏ/(k k!). It takes 20 terms
through one or 116 below 40. When x is within 1/16 of the positive
zero r, subtract r in two limbs. The coefficients through degree 24
come from (r+h)Ei′(r+h) = exp(r)exp(h). This preserves the sign at
adjacent representable values. From 40 onward use the first 40
asymptotic terms k!/xᵏ times exp(x)/x. Multiply by exp(x/2) twice
with the division in between to avoid premature overflow.

For negative x, Ei(x) = −E₁(−x). For x > 0, E₀(x) = exp(−x)/x.
If 1 ≤ m ≤ 32 and x ≤ 1, use the alternating series for E₁
and advance by k Eₖ₊₁ = exp(−x) − x Eₖ. This takes at most 31
steps. Otherwise evaluate the positive-axis continued fraction

    exp(x) Eₘ(x) = 1 / (b₀ − a₁/(b₁ − a₂/(b₂ − …))),
    bᵢ = x+m+2i,    aᵢ = i(m+i−1).

The denominator ratios obey D₀ = b₀, Dᵢ = bᵢ − aᵢ/Dᵢ₋₁.
Induction gives Dᵢ ≥ x+m+i and monotonicity in x. Relative to the
first convergent, successive positive increments Δᵢ start at Δ₀ = 1
and multiply by aᵢ/(Dᵢ Dᵢ₋₁). The next multiplier is bounded by
(i+1)/(x+m+i+1). Summing those product bounds after i = k gives
Δₖ(k+1)/(x+m−1), by telescoping. This also bounds relative
truncation error since each convergent is at least the first.

Select the length at compile time for the smallest relevant x,
one for m ≤ 32 and zero otherwise. For m ≥ 33 at zero the ratio
i/(m+i) decreases with m, so m = 33 suffices for the worst case
in that range. The 32 smaller orders can be checked directly.
The largest k needed for a bound below 10⁻¹⁶ is 117. Round the
coefficient count up to a multiple of four. The [tests](../tests/test_exponential_integral.mojo)
include orders 32 and 33 and the maximum order.

To remove serial divisions at runtime, form numerator and denominator
polynomials at compile time. At level i divide both by m(m+1)…(m+i).
For either scaled polynomial C, its increment at step i ≥ 1 is

    Cᵢ − Cᵢ₋₁ = (x Cᵢ₋₁ + i(Cᵢ₋₁ − Cᵢ₋₂))/(m+i).

Update coefficients from high to low so the lower index still holds
its old value. The increments and coefficients stay nonnegative.
Evaluate at most degree 119 and take the ratio. This gives bounded
runtime even at order 2³²−1. The truncation analysis concerns exact
arithmetic. The comparison panels also measure floating-point error.

## Riemann zeta

[Zeta](../src/datastructures/riemann_zeta.mojo) uses the first nine
Dirichlet terms followed by Euler–Maclaurin at N = 10. Compute powers
of 2, 3, 5 and 7 and form powers of the composite integers by
multiplication. Feed four pairs and the tail to the selected policy,
starting at 1. With (s)ᵣ the rising factorial, the tail is

    10⁻ˢ [10/(s−1) + 1/2
          + Σₖ₌₁¹⁰ B₂ₖ (s)₂ₖ₋₁ / ((2k)! 10²ᵏ⁻¹)].

The even Bernoulli coefficients are shared with the
[gamma family](gamma-functions.md). Near s = 1 use the pole term
plus Euler's constant for |s−1| < 10⁻⁸. Near zero use
−1/2 − s log(2π)/2 for |s| < 10⁻⁹. From 54 onward the terms
beyond 1 sum to at most 2⁻ˢ(1 + 2/(s−1)), below half a binary64
step at one.

For s < −1/4 handle even integers first. Else set q = 1−s and use

    ζ(s) = 2 sin(πs/2) Γ(q) ζ(q) / (2π)ᑫ.

Compute the sign from a reduced sine and the magnitude from logarithms.
Within 10⁻⁹ of the logarithmic overflow boundary, recompute the
logarithm relative to 2¹⁰²⁴ with two limbs and rescale. In this
region q > 250, so replacing ζ(q) by 1 costs less than 2⁻²⁴⁹.
At s < −300 any nonzero sine factor has magnitude at least 2⁻⁴⁴
because distinct binary64 inputs there are at least 2⁻⁴⁴ apart.
Already at q = 301, 2 Γ(q)/(2π)ᑫ exceeds 2¹⁰²⁴·2⁴⁴ and increases
thereafter. The remaining nonzero results therefore overflow.
[Tests](../tests/test_riemann_zeta.mojo) cover adjacent values on
both sides of two thresholds, the pole, trivial zeros, half-integers,
finite sums and three accumulation policies.

## Cardinal sine

The [normalized function](../src/datastructures/cardinal_sine.mojo)
uses x = n+r, n a rounded integer and |r| ≤ 1/2. Test if n/2 is
integral to restore (−1)ⁿ. No conversion to a machine integer or
formation of πx at huge x is needed. The
[shared reduction](../src/datastructures/_pi_reduce.mojo) switches
sine and cosine around the quarter cell. Thus |z| ≤ π/4 for the
degree-22 polynomials in z for cos(z) and sin(z)/z. Exact integer
and half-integer sine and cosine zeros survive reduction.

For |x| ≤ 1/4 use the series for sinc directly. Evaluate the odd
derivative as x times its polynomial in (πx)² through degree 23 in x.
The linear factor preserves tiny derivatives. For the other inputs
use (cos(πx)−sinc(x))/x. At nonzero integers n this gives (−1)ⁿ/n.
A complete central SIMD group can bypass phase reduction.
[Whittaker–Shannon interpolation](cardinal-interpolation.md#finite-sinc-series)
uses the same formulas for its nearest sample.

`sinc_radians` evaluates sin(x)/x directly outside |x| ≤ π/4 and
uses the series inside. [Quaternion interpolation](e-series/slerp.md)
shares that series. For very small groups (|x| ≤ 3·10⁻⁹) the ratio
may be replaced by 1 and the normalized derivative by −π²x/3.
[Tests](../tests/test_cardinal_sine.mojo) check signed symmetry,
removable limits, half steps, neighboring floats and nonfinite errors.
The pinned stdlib supplies SIMD arithmetic, fused multiply-add, sine,
cosine, exponential and logarithm. Its trigonometric functions serve
as direct checks on moderate arguments with the same units.
