# Separable and stiff ODE steps

| System | Use | Work beyond callbacks |
|---|---|---|
| Autonomous q′ = v(p), p′ = f(q) | [Symplectic Euler](../examples/symplectic_euler.mojo) | Two flows, O(n) |
| The same system, reversible fourth order | [McLachlan SB3A](../examples/mclachlan.mojo) | Eleven flows, O(n) |
| Stiff y′ = f(t,y) with a dense Jacobian | [Backward Euler](../examples/implicit_euler.mojo) | O(n³ + kn²) for k corrections |
| Stiff system with a known partial time derivative | [Rosenbrock 4](../examples/rosenbrock4.mojo) | One factorization and six solves, O(n³) |

Use binary64, `--fp-mode contract=off` and a compile-time width
of 1 (default), 2, 4, 8 or 16. The solver owns a copy of each
nonempty input. Copies are independent. `len(solver)` gives the
dimension and `time()` gives the current clock. State and estimate
views expire on mutation, move or destruction.

A step is a signed increment. It must reach a distinct finite
endpoint. Integrate over the difference between that endpoint
and the accepted time, as in the [explicit solvers](explicit-steps.md).
Only a successful step commits the clock and state. A failed
callback check cannot undo external side effects. These are
fixed-step methods. For adaptive grids see [integrate_times](adaptive-integration.md).

## Separable motion

Construct `SeparableStepper[width](time, position, momentum)`
with two finite vectors of equal length. Both callbacks take a
read-only `List[Float64]` and a mutable derivative list. Fill
every component with a finite value and keep the original length.
The derivative lists start with NaNs so omissions are detected.

Call `symplectic_euler(drift, kick, step)` to drift at fixed
momentum, then kick at the new position. `mclachlan` uses the
same arguments. Its negative substeps require both flows to work
in both directions. It skips the final kick of length zero.
Both methods return the callback count. `position()` and
`momentum()` borrow the current pair. Storage and copying cost
O(n). Symplectic behavior requires a separable Hamiltonian.

## Dense stiff systems

Construct `StiffStepper[width](time, state)`. Supply a function
`system(t, y, mut dy)` as for [Dopri5](time-stepping.md).
`state()` borrows the current vector. Working storage and copying
cost O(n²). Use the [pivoted dense solver](dense-matrix.md)
for linear systems. A rejected pivot or failed substitution
raises `StepError.linear_failure()`. The heuristic pivot test
cannot certify conditioning.

For `implicit_euler(system, jacobian, step)` write all n² entries
of J into the last argument of `jacobian(t, y, mut j)`. Entry
`j[i*n+k]` is ∂fᵢ/∂yₖ. Evaluate J once at the target time and
old state. Reuse the factorization of I − hJ. The result is the
number k of simplified Newton corrections. There are k+1 system
calls. At each corrected candidate z require every residual

    |yᵢ − zᵢ + h fᵢ(t+h,z)| ≤ atol + rtol max(|yᵢ|, |zᵢ|).

Set `absolute_tolerance=` (default 10⁻¹²), `relative_tolerance=`
(default 10⁻¹⁰) and `max_iterations=` (default 16). Require finite
nonnegative tolerances with at least one positive and relative
tolerance at most one. Require 1 through Int.max−1 corrections.
Exhaustion raises `StepError.nonconvergence()`. A small residual
is a stopping criterion for the implicit equation. It gives no
bound on discretization error.

For `rosenbrock4(system, jacobian, step)` use
`jacobian(t, y, mut j, mut partial_t)` at the old state and time.
Supply the same row-major J and the n partial derivatives ∂fᵢ/∂t
at fixed y. For an autonomous system fill that vector with zeros.
Return six system calls. `estimate()` borrows the embedded correction.
`error_ratio(atol, rtol)` gives its maximum magnitude divided by
the same component scales as above. At zero scale the result for
that component is zero for a zero correction, infinity otherwise.
The estimate is diagnostic. A large ratio does not reject the
step. Use [a pending trial](rosenbrock-control.md) to inspect
the result before committing it.

## Errors and comparison

Malformed or incomplete derivative outputs raise
`StepError.invalid_derivative(stage)` with one-based call index.
Invalid Jacobian or time-partial outputs raise `invalid_jacobian`.
`no_trial` means no Rosenbrock step has succeeded since the most
recent attempt. A failed attempt invalidates the previous estimate.

The fourth time coefficient follows the autonomous system obtained
by adding t′ = 1. Its sign differs from the pinned Boost default.
See the [convergence test](e-series/review-wave48.md#time-as-a-state-variable)
and [direct comparisons](references.md#boostodeint-separable-and-stiff-steps).
