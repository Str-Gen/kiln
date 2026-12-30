# Adaptive Rosenbrock integration

Extend the [fixed Rosenbrock method](stiff-steps.md) with
trial inspection, error control and interpolation. The
pinned standard library supplies lists, borrowed spans,
finite checks and elementary arithmetic. Kiln supplies the
integrator, pivoted LU and error policies.

## E313 · Solved stages and transactions

Use `StiffStepper[width]` with a finite initial time and
a nonempty finite vector. Choose width 1 (default), 2, 4,
8 or 16. The solver owns its state. Copying takes O(n²)
work and storage and includes any pending trial.

Call `rosenbrock_trial(system,jacobian,h)` to compute a
candidate. The accepted `time()` and `state()` stay unchanged.
Use the [fixed-step callbacks](stiff-steps.md) and supply a
finite nonzero h. The rounded endpoint must be distinct and
finite. Use the actual difference between those times in
the equations. One Jacobian and six derivative evaluations
produce six solved increments and a corrected endpoint.
The call returns the derivative count. Callback side effects
are observable even when a later stage fails.

A single factorization of I − h J/4 solves all six systems.
Each right-hand side uses only the accepted state and earlier
stages. The candidate is complete only after the sixth solve
and finite-state check. Factoring costs O(n³), six substitutions
cost O(n²), and storage is O(n²) including the workspace.
Callback work is additional. Keep the
[time-derivative sign](e-series/review-wave48.md#time-as-a-state-variable)
for forced systems.

| Method | When available | Result |
|---|---|---|
| `trial_time()`, `trial_state()` | Pending | Candidate time and borrowed solution |
| `stage(k)` | Pending or accepted | Borrow increment k, numbered 1 to 6 |
| `estimate()` | Pending or accepted | Borrow stage 6, the embedded correction |
| `accept()` | Pending | Swap endpoints, preserving the stages |
| `discard()` | Pending | Invalidate candidate and stages |

These queries and mutations take O(1). Outside the indicated
state they raise `StepError.no_trial()`. For a valid estimate
an invalid stage raises `index_out_of_bounds()`. End views
before mutating, moving or dropping the solver. Every attempt,
including a failed trial or an implicit Euler step, invalidates
the old estimate and pending candidate. Errors leave the accepted
solution intact. `rosenbrock4` computes and accepts one trial.

Run `pixi run test-rosenbrock-trial` and
`pixi run example-rosenbrock-trial` for the
[checks](../tests/test_rosenbrock_trial.mojo) and
[example](../examples/rosenbrock_trial.mojo).

## E314 · Scaled corrections

For a pending or accepted estimate use the following methods
with `(absolute_tolerance, relative_tolerance)`. Both must
be finite and nonnegative. At least one must be positive
and the relative tolerance must be at most one. Raise
`StepError.invalid_tolerance()` before checking for
`no_trial()`. These methods preserve the solver.

Let qᵢ be the magnitude of the sixth solved increment
divided by atol + rtol max(|oldᵢ|, |newᵢ|). A zero
correction always contributes zero. A nonzero correction at
a rounded zero scale contributes infinity. Halve numerator
and both denominator terms before division if the sum of
the terms overflows. Both endpoints are stored regardless
of which is currently accepted.

* `scaled_errors` returns the qᵢ in an independent list.
* `error_ratio` returns their maximum.
* `rms_error` returns the square root of the mean of their
  squares. Any infinite component gives infinity.

Compute ratios in full SIMD groups then handle the tail
with the scalar rule. Accumulate in component order. After
each nonzero term keep a maximum p and a sum S of squares
normalized by p. A new maximum x changes S to
1 + S(p/x)² and replaces p with x. Otherwise add (x/p)².
Thus S stays between one and n for any nonzero input,
up to rounding. All-zero input keeps p = S = 0. Return
p sqrt(min(1,S/n)), dividing before rescaling to avoid
overflow even if the Euclidean norm exceeds binary64 range.
A tiny contribution can round away. These are local error
indicators, with no global accuracy guarantee.

The methods take O(n) work and O(width) scratch or less.
Only the list allocates O(n) output. Use
`pixi run test-rosenbrock-error` for the
[ordered norm and extreme-scale tests](../tests/test_rosenbrock_error.mojo)
and `pixi run example-rosenbrock-error` for the
[comparison of the two norms](../examples/rosenbrock_error.mojo).

## E315 · Bounded retries

Use `controlled_step(system,jacobian,h)` for a single
adaptive advance. Supply the trial callbacks, the initial
signed step and optional keywords `absolute_tolerance`,
`relative_tolerance` (both default 10⁻⁸) and `max_retries`
(default 8). First check the tolerances as for RMS, then
require 0 ≤ max_retries < Int.max // 6 or raise
`StepError.invalid_budget()`. Use the same equation
throughout the retries. Call `reset_controller()` before
changing equations or parameters. It clears feedback in
O(1) without altering the solution, trial or estimate.
A change of direction or tolerances also clears feedback.
Manual trials, fixed advances and implicit Euler attempts
start a new history.

Each attempt computes the trial and its RMS error e.
Accept exactly when e ≤ 1. The returned `ControlledStep`
contains the final actual signed increment `step`, signed
proposal `next_step`, final RMS `error_ratio`, `attempts`,
system `evaluations` and one of three statuses.

| Status | Effect |
|---|---|
| `accepted` | Advance once, retaining the stage solves and estimate. Use the proposal as a starting step for the next call. |
| `exhausted` | Leave time and state unchanged. A smaller proposal is available for a new attempt. |
| `resolution_limit` | Leave time and state unchanged. No shorter step was found. The proposal is zero. |

Use the positive divisor e^(1/4) / 0.9. On acceptance
after a previous success with step g and stored error r,
also compute (g/h) sqrt(e / sqrt(r)) / 0.9. Take the larger
divisor, clamp to [1/6,5] and divide h by it. The nested
roots avoid squaring a tiny error. Store r = max(e,0.01)
only after success. A rejection prevents growth at the next
success, including across exhausted calls. If the accepted
proposal overflows or rounds to zero, retain h. The caller
must still check domain boundaries and clock range.

On rejection discard the trial. If the proposed endpoint
rounds to either end, try its next representable neighbor
toward the other end. Retry only with a distinct clock and
a strictly smaller time difference. Stop after at most
1 + max_retries attempts. The loop performs six derivative
calls and one Jacobian call per complete attempt, taking
O(attempts n³) work plus callbacks and O(n²) workspace.
Trial errors propagate immediately. Failed calls preserve
accepted state and time, clear pending stages and retain
feedback from any completed rejections. Effects of callback
calls persist.

Run `pixi run test-rosenbrock-control` for the
[feedback, rollback and convergence checks](../tests/test_rosenbrock_control.mojo)
and `pixi run example-rosenbrock-control` for a
[bounded advance to a final time](../examples/rosenbrock_control.mojo).

## E316 · Owned dense output

Construct `RosenbrockDenseStep(solver)` after a successful
trial or acceptance. It copies the two endpoints and stores
two coefficient vectors C and D. The snapshot survives a
discard, a new attempt or destruction of the solver. It
performs no callback and cannot commit the solver. Without
a current estimate raise `StepError.no_interval()`. Reject
nonfinite coefficients with `arithmetic_failure()`. Taking
or copying the snapshot costs O(n) work and storage, moving
it costs O(1).

`len`, `start_time()` and `end_time()` give dimension and
clocks in O(1). The first time can be larger on a backward
step. Set h = end − start, u = (t − start)/h and
v = (end − t)/h. Let a and b denote the endpoint states.
C and D are the d2 and d3 rows of the
[continuous extension](references.md#boostodeint-adaptive-rosenbrock-steps)
applied to the first five solved increments.

    P(t)  = v a + u b + u v C + u² v D
    P′(t) = (b − a + (v − u) C + u (2v − u) D) / h

Since v = 1 − u, the correction vanishes at both ends.
Differentiating with du/dt = 1/h gives the second line.
This is the slope of the interpolant. It can differ from
evaluation of the right-hand side at a sample.

Use `component(t,i)` and `component_derivative(t,i)` in
O(1). Use `value[width](t)` and `derivative[width](t)`
for a new list in O(n) work and storage. Choose width
1 (default), 2, 4, 8 or 16. The scalar tail and SIMD
lanes evaluate the same expression. Check indices before
time, raising `index_out_of_bounds()` for i outside [0,n).
Nonfinite times and extrapolation raise `outside_interval()`.
Return the stored endpoint bits for values. Form interior
values from the closer endpoint, falling back to a weighted
sum if the difference overflows. For an overflowing slope
numerator retry with all four terms scaled by 1/8. Raise
`arithmetic_failure()` on a nonfinite result. No partial
output escapes and the snapshot stays unchanged.

Run `pixi run test-rosenbrock-dense` for the
[interpolation checks](../tests/test_rosenbrock_dense.mojo)
and `pixi run example-rosenbrock-dense` for the
[state and slope example](../examples/rosenbrock_dense.mojo).
