# Bessel and Airy functions

Use `pixi run example-cyl-bessel` to evaluate a shared real order
at many points. The other examples are
[modified functions](../examples/modified_bessel.mojo),
[derivatives](../examples/bessel_prime.mojo) and
[Airy functions](../examples/airy.mojo).

| Target | Public functions | Meaning |
|---|---|---|
| E089 | `cyl_bessel_j(v,x)`, `cyl_neumann(v,x)` | Ordinary Jᵥ and Yᵥ |
| E090 | `cyl_bessel_i(v,x)`, `cyl_bessel_k(v,x)` | Modified Iᵥ and Kᵥ |
| E091 | Append `_prime` to each name above | First derivative with respect to x |
| E092 | `airy_ai(x)`, `airy_bi(x)`, `airy_ai_prime(x)`, `airy_bi_prime(x)` | Two real solutions of y″ = xy and their first derivatives |

Every scalar input and result is Float64. Append `_many[width]`
to any of these names to replace x by a borrowed span. The order
is fixed across the span. Width defaults to 1 and can be 1, 2,
4 or 8. The result is a fresh `List[Float64]` in input order.
Empty input gives an empty result after shared validation.
There is no retained borrow, mutation or invalidation. The final
group repeats its first live input to keep padding in the same
domain. Only live results are stored.

For scaled values, use `cyl_bessel_i[True](v,x)` or
`cyl_bessel_k[True](v,x)` and pass `True` as the second
batch parameter, e.g. `cyl_bessel_k_many[4, True](v,xs)`.
These compute exp(−abs(x))·Iᵥ(x) and exp(x)·Kᵥ(x) internally.
They can stay finite after the corresponding unscaled value has
overflowed or rounded to zero. The derivative functions always
differentiate the original solutions.

## Domains and errors

All arguments must be finite. Require abs(v) ≤ 1024. The real
J and I branches accept negative x for integral order. A value
changes sign for odd order, and a derivative changes sign for
even order. At zero, use the right limit. J₀(0) = I₀(0) = 1.
For positive order and nonzero integer order the value is zero.
The derivative at order 1 is 1/2, at order −1 it is −1/2 for
J and 1/2 for I, and at other integral orders or orders above
1 it is zero. Negative nonintegral orders have a pole at zero,
as do first derivatives for 0 < v < 1. Y and K require x > 0
and report a pole at zero. The Airy functions accept all finite
real inputs. Ai and its derivative can underflow on the positive
tail. Bi and its derivative can overflow.

`SpecialFunctionError` records the zero-based failing index.
Check the order and any policy coefficients first, using index
zero. Nonfinite inputs, a domain violation, a pole, failed
convergence and overflow are separate failures. Within a batch
the smallest failing input index wins, including in an incomplete
group. Underflow rounds to a subnormal or zero. The implementation
does not promise correct rounding, especially near roots and
cancellation of two solutions.

## Choosing a linear combination

Implement `BesselCombination` with a compile-time `modified`
flag and `weights(self) -> Tuple[Float64, Float64]`. The method is
called once per scalar or batch call and must supply finite real
coefficients (a,b) independent of x. Use `cylinder(v,x,policy)` for
a·J + b·Y or a·I + b·K, and `cylinder[True]` for its derivative.
The corresponding batch call is
`cylinder_many[width, derivative](v,xs,policy)`. The defaults
are 1 and False. Require strictly positive x for the combination,
including when a coefficient is zero. The same return and error
rules apply. See the [policy tests](../tests/test_bessel_prime.mojo)
for both ordinary and modified implementations.

## Cylinder kernels

Split the absolute order into a nonnegative integer and centered
remainder u in [−1/2,1/2]. Extremely small orders use their
signed value directly so a subnormal reflection coefficient
cannot spoil the derivative. Otherwise use the real reflection
identities with sine and cosine of πv reduced in half cells.
For positive v, J₋ᵥ = cos(πv)Jᵥ − sin(πv)Yᵥ and
Y₋ᵥ = sin(πv)Jᵥ + cos(πv)Yᵥ. K is even in v and
I₋ᵥ = Iᵥ + 2 sin(πv)Kᵥ/π. Apply these identities to the
coefficients once. Keep exponents separate for extreme weights.

The seed pair carries Fᵤ and x·Fᵤ₊₁. This keeps the neighbor
finite even at the smallest positive input for order zero.

- Half-integral orders use the elementary sine, cosine and
  exponential solutions.
- Through x = 2 a coupled power series computes the dominant
  solution. The two powers of x/2 cancel near integral orders.
  Evaluate their difference with `expm1`, hyperbolic functions
  and the analytic Euler-constant limit. The compile-time loop
  takes 14 steps. At x ≤ 2 the factorial denominator dominates
  the powers of x²/4.
- For 2 < x < 24 use the continued fraction for scaled K at x
  or at −ix for the ordinary Hankel function. Carry the product
  of the growing coefficients and shrinking recurrence. The two
  sums must both converge within 512 terms. Each SIMD lane
  stops independently.
- At x ≥ 24 evaluate a 20-term asymptotic correction in paired
  reverse order. For an ordinary wave reduce x separately from
  the order-dependent phase shift. For modified functions use
  the expansion directly at the requested order only when
  x ≥ (abs(v)+1)²/2 as well.

Every forward step moves the pair from orders j,j+1 to j+1,j+2
by the three-term recurrence. Y and K advance forward. J advances
forward in the oscillatory region. For recessive J and scaled I,
compute r = x·Fᵥ₊₁/Fᵥ by backward substitution. The Wronskian
fixes the missing normalization. With second solution G the
denominator is r·Gᵥ − x·Gᵥ₊₁ for J and r·Gᵥ + x·Gᵥ₊₁ for I.
The respective numerators are 2/π and 1. Recover slopes from
v·Fᵥ/x − Fᵥ₊₁, changing the minus to plus for I.

The normal path operates on independent SIMD coordinates.
Recover an extreme lane using mantissas and separate exponents,
including when a companion overflows before the desired answer.
For borderline singular values at x ≤ 1, reevaluate the difference
from log(2¹⁰²⁴) with two-word arithmetic. Near zero order the
two powers both matter in the slope. Elsewhere at this boundary
the dominant power and a short series determine the result.

## Airy kernels

At abs(x) ≤ 2, the differential equation gives
c[j] = c[j−3]/(j(j−1)). Generate two 12-term tables at compile
time, starting at degrees 0 and 1. Their derivatives use the
same recurrence. Four independent Horner chains evaluate each
table in x³.

For larger magnitude a, use the cylinder identities of orders
1/3 and 2/3 at t = 2a√a/3. Positive arguments use scaled K or a
scaled combination of I and K. Restore the exponential only after
multiplying by the amplitude. At x ≥ 110 the decaying result
rounds to zero and the growing result overflows. Negative x uses
a combination of J and Y with an FMA-based residual for the phase.
At a ≥ 2³⁶, the first omitted oscillatory correction is below
2·10⁻¹⁷ times the envelope. Reduce a√a/(3π) in cycles with a
fixed 1,728-bit fractional expansion and six Newton steps for
the reciprocal square root. The largest binary64 input needs
at most 1,536 bits of exponent shift. Finish with sine and cosine
of the reduced phase. This path reuses the native dyadic arithmetic.

## Bounds and overlap

For fixed binary64 precision a cylinder call takes O(1+abs(v))
work and constant space. The order loop is linear and the
backward depth is bounded by the direct-expansion threshold.
The continued fraction has a fixed cap. Airy work and space are
constant for one input, including the bounded dyadic path.
For n inputs multiply the scalar work bound by n and include
constant setup plus the cost of the policy call. Scratch is
O(width), output O(1+n). These counts use the loop invariants
and summation method of CLRS, fourth edition, chapters 2 and 3.

The pinned stdlib supplies `j0`, `j1`, `y0` and `y1`. The native
suite compares the overlapping orders on positive inputs and
also checks series, symmetries, recurrences and Wronskians.
See the [comparison procedure](references.md#wave-function-panels)
and the [wave review](e-series/review-wave23.md).
