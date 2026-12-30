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
