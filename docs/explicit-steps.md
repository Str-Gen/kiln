# Fixed-step integration

[Classical RK4](../examples/rk4.mojo) · [Modified midpoint](../examples/modified_midpoint.mojo) · [Cash–Karp](../examples/cash_karp.mojo) · [Fixed grid](../examples/integrate_n_steps.mojo) · [Review](e-series/review-wave46.md)

Construct `ExplicitStepper(time, state)` with a finite `Float64`
clock and a nonempty span of finite `Float64` components. The solver
copies the initial values. It owns the state and work arrays. Use
`solver.time()`, `len(solver)` and `solver.state()` to inspect it.
State and estimate spans expire on mutation, move or destruction.
An independent copy costs O(n) for n components. A move costs O(1).

Use the [Dopri5 callback convention](time-stepping.md). A nonraising
`system(t,y,mut dy)` reads an immutable list and fills every entry
of dy with a finite derivative. Keep the length fixed. A missing
value or length change raises `StepError.invalid_derivative(stage)`
with a one-based stage. The solver checks intermediate states and
the final result before publishing a step. An error preserves the
last accepted state and time. Callback effects remain visible.

| Method | Calls | Result |
|---|---:|---|
| `solver.rk4(system,step)` | 4 | Classical fourth-order step |
| `solver.modified_midpoint(system,step,m)` | m+1 | Smoothed second-order estimate with 1 to 65,535 substeps, default 2 |
| `solver.cash_karp(system,step)` | 6 | Fifth-order step with a fourth-order companion |

All three methods commit one successful step and return the call
count. `solver.estimate()` borrows the fifth minus fourth order
difference after Cash–Karp. It is an indicator of local error.
Before that step and after another attempt it raises `no_trial`.
For automatic step selection use [controlled Dopri5](time-stepping.md).

Require a finite, nonzero signed step. Use the actual difference
between representable endpoints. A stalled clock or a midpoint
substep rounded to zero raises `no_progress`. Interior stage times
can round to the same value. A nonfinite result, intermediate or
estimate raises `arithmetic_failure`. Extreme slope differences can
overflow even if an exact expression would have a finite result.

## Fixed grids

`integrate_n_steps(solver,system,observer,step,count)` observes the
initial state and then each accepted state, returning the final time.
Set `method=ExplicitMethod.cash_karp` or `ExplicitMethod.modified_midpoint`
to change the default `ExplicitMethod.rk4`. The midpoint scheme
also accepts `substeps=`. Use a raising observer with arguments
`(Float64,List[Float64])`. Read its values during the call or copy
them for later. The solver already owns the state being reported
when an observer fails.

A count of zero still validates the method parameters and reports
the starting point once. A negative count raises `invalid_budget`.
One fused multiply-add computes the endpoint at each positive index
from the starting time, avoiding cumulative addition drift. Stop
before a stalled step or reversal. The initial observation and
prior accepted steps remain visible on failure.

The solver uses O(n) storage. Each evaluation incurs O(n) work
in addition to the callback. The driver adds O(1) space and one
observer call per grid point. Specify `ExplicitStepper[width]` with
width 1 (default), 2, 4, 8 or 16 to group independent coordinates.
A short tail runs scalar. The stage order and callback count stay
the same at every width.
