# Real symmetric elliptic integrals

For positive arguments put `D(t) = √((t+x)(t+y)(t+z))`. The following
integrals run from zero to infinity. The first and fourth functions
also handle real Cauchy principal values at an interior pole.

| Call | Integrand | Finite real arguments | Example |
|---|---|---|---|
| `ellint_rc(x, y)` | `1 / (2(t+y)√(t+x))` | x ≥ 0, y ≠ 0 | [RC](../examples/ellint_rc.mojo) |
| `ellint_rf(x, y, z)` | `1 / (2D(t))` | nonnegative with at most one zero | [RF](../examples/ellint_rf.mojo) |
| `ellint_rd(x, y, z)` | `3 / (2(t+z)D(t))` | RF domain with z > 0 | [RD](../examples/ellint_rd.mojo) |
| `ellint_rj(x, y, z, p)` | `3 / (2(t+p)D(t))` | RF domain with p ≠ 0 | [RJ](../examples/ellint_rj.mojo) |

For example, `ellint_rf(0, 1-k*k, 1)` gives the complete first-kind
integral for |k| < 1. Near either endpoint, forming `(1-k)*(1+k)`
preserves the small positive difference. RD is the specialization of
RJ with p = z. For two equal positive coordinates RF reduces to RC.

## Calling and failures

Use `Float64` scalars or append `_many[width]` to any name and pass one
immutable span of `Float64` per argument in the same order. Equal empty
spans produce an empty list. Width defaults to 1 and can be 1, 2, 4
or 8. The result owns its storage. A call retains no references, changes
no input and invalidates no view. Repeating the first live input of a
short block pads all coordinates consistently.

The error type is `SpecialFunctionError`. A shape mismatch precedes any
value check. Otherwise the first failing input wins, counting from zero
within the supplied spans. A scalar uses index zero. Check nonfinite
values first, then negative radicands, then a forbidden zero or multiple
zeros. These yield `nonfinite_argument`, `domain` and `pole` respectively.
A negative y for RC or negative p for RJ is intentional. Return a
rounded subnormal or zero at underflow. Report `overflow` when the result
exceeds binary64 range and `convergence_failure` on iteration exhaustion.
The caller receives no partial list on failure.

For the bounded binary64 domain the work and storage per scalar are
constant. A batch of n inputs uses O(1+n) time, O(width) temporary
storage and O(n) output. Lanes that finish early keep their state
while neighbors continue. An exceptional exponent or pole correction
can require substantially more work than a typical lane.

## Method

The [kernel](../src/datastructures/carlson.mojo) shifts x, y and z by
the sum of pairwise products of their roots, then divides by four.
RJ shifts p as well. This quarters the spread. RF is invariant under
the step. RD and RJ add a correction before multiplying the remaining
coefficient by one quarter. Once the spread is at most 1/2048 of the
least argument, a fifth-order expansion about the weighted mean uses
the second through fifth powers of the relative deviations. RD and RJ
count the repeated denominator twice in the mean.

RC uses angles or a hyperbolic sine inverse, with explicit coincident
roots. RJ also uses RC inside the recurrence. Close ratios use a short
series for the integral of `1/(1+e*t²)` on [0,1]. Power-of-four scaling
keeps ordinary products within range. Extreme exponent gaps use a
separate signed mantissa and exponent. The ordinary and wide recurrences
have caps of 704 and 1,100 iterations. For positive p greater than the
largest radicand by a factor above 2¹²⁴, replacing RJ by `3RF/p` has
absolute error at most `3π/(2p√p)`.

### Preserving a small principal value

Sort x ≤ y ≤ z and put q = −p > 0. For nearby scales a positive-parameter
RJ, RF and RC remove the pole. When z dominates y and q by more than
32 and x > 0, that transformation can lose the entire answer. Instead
subtract the value of `1/√(z+t)` at t = q inside the integral. The
elementary part of RJ, divided by three, becomes

`asinh((√(xy)-q)/(√q(√x+√y))) / √((x+q)(y+q)(z+q))`.

Use the difference of products xy − q², recovered with fused operations,
to evaluate the small numerator. This includes the case where it is
exactly zero. For the smooth part set `a = √(1+q/z)` and subtract
`a/(1+a) * (RF - C/√z) / (z+q)` from the elementary part. Here C is
half the integral in `log t` of

`√(t/(t+x/z)) √(t/(t+y/z)) t / ((s+1)(s+a)s)`, where `s = √(1+t)`.

The integrand is bounded by t/4 at the lower end and by 1/√t at the
upper end. A fixed trapezoidal sum with half-octave spacing samples
from 2⁻⁶⁰ through 2¹²⁰·⁵. This bounds the omitted tails independently
of the ratio z/x. The discretization and rounding budgets are tested
empirically. See [measurements and limitations](e-series/review-wave24.md).
