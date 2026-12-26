# Roots in a sign bracket

[Implementation](../src/datastructures/root_finding.mojo) ·
[TOMS 748 example](../examples/toms748.mojo) ·
[Derivative example](../examples/safeguarded_newton.mojo) ·
[Tests](../tests/test_toms748.mojo) and [policy tests](../tests/test_safeguarded_newton.mojo)

Use `toms748_solve(f, lower, upper)` when only function values are
available. Use `safeguarded_newton` with a callback returning the pair
(f, f′). For second derivatives, `safeguarded_root[HalleyStep]` takes a
triple (f, f′, f″). Each solves one continuous real function over a
finite interval. A sign bracket can miss tangencies. To enumerate roots
of low-degree polynomials, including tangencies, see [real roots](real-roots.md).

## Shared contract

- Inputs and endpoint arithmetic use Float64. Require lower < upper with
  finite endpoints and finite difference. Require a zero endpoint or
  finite function values of opposite signs. The function should remain
  continuous and deterministic throughout the solve.
- `absolute` and `relative` default to 10⁻¹² each. Both must be finite
  and nonnegative, with at least one positive. The default call limit
  `max_evaluations` is 128 and the minimum is two. The solver validates
  these options before calling the function.
- Evaluate the lower and upper endpoints in order, even on a lower
  endpoint zero. A nonfinite value aborts at the offending call.
  Otherwise each new evaluation is strictly inside the current interval.
  The solver borrows the callback during the operation, retains no
  references to it and never mutates the interval supplied by the caller.
- The owned `RootBracket` stores lower and upper coordinates, both cached
  values, total evaluations and a `RootStatus`. Its constant-time
  `estimate()` chooses the endpoint of smaller absolute residual, preferring
  the lower endpoint on a tie. A sampled zero collapses the interval.
  An evaluated zero can be a consequence of floating-point rounding.
- Status `converged` means the computed width is at most
  `absolute + relative * max(abs(lower), abs(upper))`. The stopping
  rule uses binary64 arithmetic. An overflowing tolerance accepts any
  allowed interval. Width convergence takes priority over an exhausted
  budget. Otherwise `budget_exhausted` retains the final bracket at the
  call limit, and `precision_exhausted` means no interior point can be
  sampled. A small residual alone does not establish a width bound.

| RootError | Trigger |
|---|---|
| `invalid_interval` | Unordered, empty or nonfinite interval or width |
| `invalid_tolerance` | Negative, nonfinite or both zero |
| `invalid_budget` | Fewer than two evaluations allowed |
| `nonfinite_value` | NaN or infinity returned as f(x) |
| `no_sign_change` | Neither endpoint is zero and their signs agree |

## Why the bracket survives

Use the loop-invariant method of CLRS, fourth edition, chapter 2. At
entry the cached endpoints either coincide at a zero or have opposite
signs. Never multiply the endpoint values to test this property. A
nonzero interior sample replaces exactly the endpoint of the same sign.
A zero becomes both endpoints. Under the continuity assumption, the
intermediate value theorem ensures a root remains inside after every
accepted update. Rounding in the function itself can violate that
assumption. The bracket refers to the function that the caller evaluates.

All policies use bounded per-step arithmetic and O(1) scratch with no
solver heap allocation. They take O(B) work for B allowed calls, plus
the cost of callbacks. The periodic midpoint bounds the number of
unproductive interpolation attempts. A midpoint halves the interval
in exact arithmetic. Near machine resolution a rounded midpoint may
coincide with an endpoint. Exhaustion is a returned status the caller
can inspect.

## TOMS 748

Start with a secant step, using a ratio of the smaller to the larger
absolute function value, then take a quadratic step. Keep the two
discarded endpoints as interpolation history. Each subsequent cycle
tries two inverse cubic interpolants and a doubled secant step. When
the width has failed to halve, force a midpoint. A trial rounded to an
endpoint first tries the next representable number toward the interior.

The inverse interpolant uses four Lagrange weights at y = 0. Normalize
the ordinates and evaluate independent factors in blocks at compile-time
width 1, 2 or 4. Accumulate coordinate differences in fixed order across
widths. Coincident ordinates or an out-of-bracket result select the
quadratic fallback, which uses two or three Newton iterations on the
interpolating quadratic in local coordinates. A singular or unusable
quadratic falls back to the secant. The loop checks each trial before
it can reach the callback.

## Derivative policies

`RootStep` specifies an implicitly copyable, deinitializable `Sample`
and pure static operations `value(sample)` and `propose(x, sample)`.
The former extracts the finite function value. The latter suggests a
coordinate and can return NaN to request bisection. The solver caches
the samples at both endpoints. It starts at the endpoint with smaller
absolute residual and accepts only interior proposals. A proposal that
rounds to the starting endpoint tries its interior neighbor. After three
attempts without halving the bracket, the fourth step is a midpoint.

`NewtonStep` subtracts f/f′. `HalleyStep` divides this correction by
1 − ff″/(2f′²) when the second-order term has magnitude below one,
falling back to Newton otherwise. Both decline a zero or nonfinite
slope. The [test suite](../tests/test_safeguarded_newton.mojo) adds
a custom policy. The callback sequence depends on the preceding result,
so function evaluations within a single bracket remain sequential.

The [reference panel](references.md#real-root-solver-panels) compares
matching returned values and explicitly records differing stopping
rules. See [wave 10](e-series/review-wave10.md) for counts, estimates
and measurements.
