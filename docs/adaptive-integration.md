# Adaptive integration and observations

[Endpoint example](../examples/integrate_adaptive.mojo) · [Grid example](../examples/integrate_times.mojo) · [Attempt budget](../examples/step_budget.mojo) · [Observers](../examples/observer_list.mojo) · [Review](e-series/review-wave47.md)

Both drivers advance an existing [Dopri5](time-stepping.md) and
return an `IntegrationReport`. Pass a nonraising system callback
and a raising `observer(time,state)`. The observer borrows a read-only
`List[Float64]` for the call. Copy the list to retain samples.
Keep the differential equation and its parameters unchanged throughout
a run. The first attempt evaluates all seven stages. Later attempts
reuse the initial derivative and make six evaluations, including
after rejection.

## Selecting observations

`integrate_adaptive(solver,system,observer,end,step)` calls the observer
at the initial time and after each accepted step. It clips the final
proposal to end, preserving the requested clock even when `t+(end-t)`
would round to a different value. If already there, observe once.

`integrate_times(solver,system,observer,times,step)` checks every
requested time before any callback. Supply a finite monotone span
in the direction of step, starting at or beyond the current clock.
An empty span produces no observations. Repeated times produce
repeated observations. Stop at the last requested point. Several
samples can come from one accepted interval. Specify `integrate_times[8]`
to interpolate eight components together. Widths 1 (default), 2,
4, 8 and 16 preserve component order with a scalar tail.

Both drivers require a finite, nonzero signed initial step.
`absolute_tolerance` and `relative_tolerance` default to 10⁻⁸ and
follow the [controlled-step rules](time-stepping.md). The error
estimate controls local steps. No global bound or event detection
is implied.

## Stopping and resuming

| Report status | Meaning |
|---|---|
| `completed` | All requested observations have run. |
| `attempt_limit` | The run used its total trial budget. |
| `interval_limit` | The run used its budget since the last observation. |
| `resolution_limit` | The proposed change rounds to no progress, or rejection leaves no representable shorter step. |

The report includes `accepted`, `rejected`, `attempts()`, `evaluations`,
`observations`, accepted `time` and signed `next_step`. The latter is
zero at the resolution limit. To continue after budget exhaustion
use the accepted solver, the proposal and the unobserved suffix.
The adaptive endpoint driver will report its starting point again.

Set `max_attempts` (default 100,000) and `max_between` (default 500).
Both count accepted and rejected trials. An accepted interval without
a requested point still consumes work. `StepBudget(total,between)`
exposes the same counter protocol separately. `consume()` checks
both limits before incrementing. `observed()` resets only the gap.
Zero permits no attempts and negative limits are invalid. The total
must fit in `Int.max // 7` to bound the evaluation count.

Invalid inputs raise `StepError` before observation. The first trial
invalidates a pending trial or dense interval. Derivative and observer
errors propagate with earlier effects visible. An observer error
inside an interpolated interval leaves the solver at its accepted
end, which may be ahead of the failing sample. The driver never
rolls back a committed step.

## Observer lists and costs

Implement `ODEObserver.observe` and append owned instances to
`ObserverList[O]`. It supports move-only entries and nested lists.
`observe` visits in insertion order, stopping on error. `completed()`
counts successful visits in the last call. On failure it gives the
index of the entry that raised. Indexing borrows the entry until the
next mutation, move or drop. Appending costs amortized O(1).

For n components, a attempts and s samples, allow O(n(a+s)+1)
work plus callbacks. The endpoint driver adds constant scratch.
The grid driver uses O(n) scratch and reuses an interpolation buffer.
The observer list adds O(k) work per full visit and O(k) storage
for k observers.
