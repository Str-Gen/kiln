# Legendre integrals and Jacobi functions

Use a **modulus** `k`. If a formula uses the parameter `m`, the
relationship is `m = k²`. All inputs are real, finite `Float64` values.
The optional angle `phi` is in radians. Omitting it gives the complete
integral. The magnitude of the binary64 constant `pi / 2` is treated as
a complete quarter in either direction.

| Call | Integrand from 0 to phi, with D = 1 − k² sin²(t) | Example |
|---|---|---|
| `ellint_1(k[, phi])` | 1 / √D | [Arc length parameter](../examples/ellint_1.mojo) |
| `ellint_2(k[, phi])` | √D | [Second kind](../examples/ellint_2.mojo) |
| `ellint_3(k, v[, phi])` | 1 / ((1 − v sin²(t)) √D) | [Characteristic v](../examples/ellint_3.mojo) |

Integrals are even in k and odd in phi. Require a real arc throughout.
Complete integrals take |k| ≤ 1. For |k| > 1 a partial arc must end at
or before the first turning point. At |k| = 1 the second kind integrates
|cos(t)| and has complete value one. The other kinds have a pole at the
first quarter. When v ≥ 1 the third kind must end strictly before
the first zero of 1 − v sin²(t). There is no principal-value continuation.

[`jacobi_elliptic(k, u)`](../examples/jacobi_elliptic.mojo) returns
a `JacobiElliptic` value containing `sn`, `cn` and `dn`. Require k ≥ 0.
For k < 1 let phi invert `ellint_1(k, phi) = u`. The outputs are
sin(phi), cos(phi) and √D at phi. At zero this reduces to ordinary
sine, cosine and one. At one the values are tanh(u), sech(u), sech(u).
Above one evaluate at modulus 1/k and argument ku, divide sn by k
and interchange cn and dn. The reciprocal convention permits negative dn.

## Calling in batches

Each `_many[width]` counterpart takes one immutable span per argument,
all the same length. Width defaults to 1 and can be 1, 2, 4 or 8.
A call borrows without mutation and returns a fresh list in input order,
including an empty list for empty spans. Scalar values have no borrowed
storage. A partial group repeats a valid lane internally and returns
only live results. No read needs padding or special alignment.

`SpecialFunctionError` reports length mismatch first, then a point error
at the earliest zero-based input index. Scalar errors use index zero.
It distinguishes nonfinite input, domain, pole, overflow and failure
of the Jacobi iteration to converge. Underflow may round to zero.
Build numerical clients with `--fp-mode contract=off` for the tested
rounding behavior.

## Method and cost

* Reflect complete quadrants into a first-quadrant arc. Reduce against
  a two-part π/2 and form the small sine or cosine from the residual.
  For |phi| ≥ 2⁴⁶ use the complete integral times the mean slope factor
  phi/(π/2). At most one quarter of bounded residual is lost.
* For complete first and second kinds iterate the arithmetic and
  geometric means of 1 and √(1 − k²). The first kind is π divided
  by twice the limit. The second multiplies this by 1 − k²/2 minus
  a weighted sum of squared half-differences. Each step doubles the
  weight and squares the order of the remaining difference.
* Other ordinary arcs reuse the [Carlson forms](carlson.md). With
  `s = sin(phi)`, `x = cos²(phi)`, `y = D` and `p = 1 − v s²`, start
  from `s RF(x,y,1)`. Subtract `k² s³ RD(x,y,1)/3` for the second
  kind or add `v s³ RJ(x,y,1,p)/3` for the third. Carry complements
  as products near a turning point. Test a crossing using a two-term
  sine calculation. For v below −8 transform the characteristic to
  (k² − v)/(1 − v) to control cancellation. For −v > 2¹¹⁶ use
  the leading arctangent term in inverse powers of √(−v), after
  reciprocal reduction when necessary.
* The Jacobi descent keeps per-lane mean ratios and their complements.
  Near a turning point use `atan2` with a separately computed cosine.
  Form the phase in two-term precision for scaled arguments above 8.
  From 2⁴⁶ on, even the product ku can overflow. Reduce turns using
  the package's dyadic arithmetic and 36 fractional 64-bit words,
  keeping enough low bits for the product of two finite binary64 values.

There are at most 10 complete mean steps and 12 ordinary Jacobi
descent levels. Phase reduction uses at most 14 two-term or 18 dyadic
steps. Fixed-precision scalar work and storage are bounded. Batch work
is O(1+n) with n owned outputs and bounded scratch per lane. Large
phase reduction uses temporary limb lists. The [measurements and
accuracy checks](e-series/review-wave25.md) describe their coverage.
