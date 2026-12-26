# Orthogonal polynomials at real points

Use a degree and a real coordinate to evaluate a classical basis
function. For example, `legendre_p(2, 0.5)` gives −0.125. When a
single degree is needed at many points, the batch APIs share the
recurrence coefficients across independent SIMD lanes.

| Family | One point | Several points | Normalization |
|---|---|---|---|
| [Legendre](../examples/associated_legendre.mojo) | `legendre_p(n,m,x)` | `legendre_p_many[w](n,m,xs)` | Condon–Shortley, signed order m. Omit m for order zero. |
| [Laguerre](../examples/laguerre.mojo) | `laguerre[r](n,alpha,x)` | `laguerre_many[w,r](n,alpha,xs)` | Generalized Lₙ^(α). Omit alpha for α = 0. |
| [Hermite](../examples/hermite.mojo) | `hermite[prob,r](n,x)` | `hermite_many[w,prob,r](n,xs)` | Physicists' Hₙ by default, probabilists' Heₙ when `probabilists=True`. |
| [Gegenbauer](../examples/gegenbauer.mojo) | `gegenbauer[r](n,lam,x)` | `gegenbauer_many[w,r](n,lam,xs)` | Ultraspherical Cₙ^(λ), including Cₙ^(0) = 0 for n > 0. |

Each scalar value and coordinate is `Float64`. Degree n is an `Int`
in [0,2³¹). Require −n ≤ m ≤ n, −1 ≤ x ≤ 1 for Legendre, finite
α > −1 for Laguerre and finite λ > −1/2 for Gegenbauer. All families
require finite coordinates. The other three accept coordinates outside
their natural orthogonality interval. Undifferentiated degree zero
gives one. The compile-time `derivative` order r ranges from 0 to 16,
defaults to zero and gives zero above the degree.

Width w is a compile-time choice of 1, 2, 4 or 8 with default 1.
Batch calls borrow an `ImmSpan` for the call, never write through it
and return a new `List[Float64]` in input order. Empty input gives
an empty list after parameter validation. A scalar uses O(n+1) time
and O(1) space. A batch of k points takes O(1+k(n+1)) work, k output
slots and O(w) scratch. No automatic degree selection takes place.
Large degrees can be expensive even when a result rounds to zero.

Failures use [SpecialFunctionError](../src/datastructures/_special.mojo).
Validate the degree, then order or shape, then the coordinates.
An invalid degree, order or finite shape reports `domain(0)`. A
nonfinite shape reports `nonfinite_argument(0)`. For coordinates, report
the first index with `nonfinite_argument`, `domain` or `overflow`.
A scalar uses index zero. There is no partial result on failure.
Finite inputs can produce subnormal values, signed zeros or a
nonfinite computed value reported as overflow.

## Recurrence and normalization

The [common evaluator](../src/datastructures/three_term.mojo) starts
with q = 0 and p = 1. At iteration k ≥ 1 it replaces (q,p) by
(p,((a x + b)p − c q)/d). Thus the stored pair always consists of
the previous two relative polynomial values. Induction on the
completed steps proves the invariant, following the loop argument
in CLRS, fourth edition, chapter 2. Each family supplies one
constant-cost step. The table uses h = abs(m), j = h+k and f = 2
for H, 1 for He.

| Family | a | b | c | d | Steps |
|---|---|---|---|---|---|
| [Legendre](../src/datastructures/associated_legendre.mojo) | 2j−1 | 0 | j+m−1 | j−m | n−h |
| [Laguerre](../src/datastructures/laguerre.mojo) | −1 | α+2k−1 | α+k−1 | k | n |
| [Hermite](../src/datastructures/hermite.mojo) | f | 0 | f(k−1) | 1 | n |
| [Gegenbauer](../src/datastructures/gegenbauer.mojo) | k−1+λ | 0 | (k−2)/2+λ | k/2 | n |

For Legendre multiply by the diagonal term. Form ρ =
√((1−x)(1+x)) to preserve small differences at the ends. For
positive m use the product of (1−2i)ρ over i = 1…h. For negative
m use the product of ρ/(2i). The signed order in the step table
then yields Pₙ^(−h) = (−1)ʰ(n−h)! Pₙ^h/(n+h)! without forming
either factorial.

For r derivatives, reduce n by r before stepping. Laguerre shifts α
by r and scales by (−1)ʳ. Hermite scales by fʳ n!/(n−r)!.
Gegenbauer shifts λ by r and scales by the product of 2(λ+i)
for i = 0…r−1. These identities follow by differentiating the
generating functions exp(−xt/(1−t))/(1−t)^(α+1),
exp(fxt−ft²/2) and (1−2xt+t²)^(−λ), respectively.

## Endpoint accuracy and scaling

Near an endpoint it is easy to subtract two large terms to get a
small polynomial. The symmetric families use t = abs(x)−1 when
abs(t) ≤ 2⁻¹⁰, applying odd parity to the relative polynomial on
the negative side. Laguerre uses t = x when abs(x) ≤ 1/2. For
these lanes the evaluator recomputes the relative polynomial with
δ₀ = 0 and the following two updates, using the previous p and δ.

- δₖ = (a t p + (k−1)δ)/d
- pₖ = (g/d)p + δₖ

| Family | a | g | d |
|---|---|---|---|
| Legendre | 2j−1 | k+2h | j−m |
| Laguerre | −1 | k+α | k |
| Gegenbauer | 2(k−1+λ) | k−1+2λ | k |

Substitute δₖ₋₁ = pₖ₋₁ − (gₖ₋₁/dₖ₋₁)pₖ₋₂ to recover the ordinary
recurrence. The small correction vanishes exactly at the endpoint.
An FMA recovers the rounding residual of the product and a
[compensated sum](../src/datastructures/_compensated.mojo) carries
small updates to the next step. For Laguerre the general recurrence
also preserves the low part of α+2k−1+r when forming the difference
with x. Even when α+1 rounds to α, L₁^(α)(α) is one.

Interleave up to four groups, with at most 16 live points. Evaluate
one requested width for short inputs and refine only groups that
touch an endpoint. [Batch traversal](../src/datastructures/_special.mojo)
pads the tail with the first live input and commits only live lanes.
An exceptional lane can be replayed with a separate binary exponent,
including the final scale. This lets a large intermediate cancel or
be divided back into range. Replay is bounded by another O(n+1)
steps per point. Floating-point recurrences remain sensitive near
polynomial zeros and outside their natural intervals. The error
budgets in the [comparison protocol](references.md#orthogonal-basis-panels)
describe those inputs. They are empirical checks, with no global
rounding guarantee.

## User-defined recurrences

Implement `ThreeTermRecurrence.coefficients(k)` to return the four
values in `RecurrenceStep(a,b,c,d)`. A
[second-kind Chebyshev example](../examples/gegenbauer.mojo) uses
(2,0,1,1) at every step. Supply finite coefficients and a nonzero d.
`RecurrencePlan(n,family)` calls the policy once for each k from 1
through n, stores independent copies and retains no borrow. Zero
degree makes no calls. An invalid coefficient reports `domain(k−1)`.
Construction and independent copies take O(n+1) time and space.

`plan.degree()` and `plan.coefficients(k)` return copies in O(1).
Require k in 1…n. Use `plan.value(x)` or `plan.values[w](xs)`
with the same finite input, ownership, failure and evaluation bounds
as above. Repeated evaluation uses the stored coefficients. Small
and large intermediate magnitudes are monitored during the recurrence.
The plan applies neither a family-specific normalization nor a
derivative identity.

The pinned stdlib supplies arithmetic, trigonometric functions,
`frexp` and SIMD. Kiln's existing [quadrature](quadrature.md) and
[Hermite quadrature](integration.md) use related recurrences to
construct nodes and weights. [Hermite splines](shape-interpolation.md)
interpolate derivative data. The [wave review](e-series/review-wave21.md)
gives the independent expansion, orthogonality and Boost checks.
