"""Controlled integration, dense observations and bounded work."""
from std.collections import ImmSpan
from std.math import isfinite
from .time_stepping import (
    Dopri5,
    DenseStep,
    StepError,
    StepStatus,
    _check_tolerances,
)


enum IntegrationStatus(Equatable, ImplicitlyCopyable, Writable):
    """Stop reason for an adaptive driver."""

    case completed
    case attempt_limit
    case interval_limit
    case resolution_limit


@fieldwise_init
struct IntegrationReport(ImplicitlyCopyable):
    """Accepted clock, signed next proposal, trial and callback counts.

    next_step is zero on a resolution limit. A completed driver
    observed every requested sample and reached the last target.
    """

    var status: IntegrationStatus
    var time: Float64
    var next_step: Float64
    var accepted: Int
    var rejected: Int
    var evaluations: Int
    var observations: Int

    def attempts(self) -> Int:
        """Count accepted and rejected steps together."""
        return self.accepted + self.rejected


struct StepBudget(ImplicitlyCopyable):
    """Check total attempts and attempts between observations in O(1).

    A zero limit permits no attempts. Failed claims never change
    the counters. Copies advance independently.
    """

    var _total: Int
    var _between: Int
    var _used: Int
    var _gap: Int

    def __init__(out self, total: Int, between: Int) raises StepError:
        """Allow nonnegative limits with total at most Int.max//7."""
        if total < 0 or between < 0 or total > Int.max // 7:
            raise StepError.invalid_budget()
        self._total = total
        self._between = between
        self._used = 0
        self._gap = 0

    def used(self) -> Int:
        """Return the number of successful claims."""
        return self._used

    def since_observation(self) -> Int:
        """Count attempts since the last call to observed."""
        return self._gap

    def consume(mut self) -> Bool:
        """Claim one attempt if both limits permit it."""
        if self._used == self._total or self._gap == self._between:
            return False
        self._used += 1
        self._gap += 1
        return True

    def observed(mut self):
        """Begin the next interval while retaining the total count."""
        self._gap = 0


trait ODEObserver(Deinitable, Movable):
    """Consume borrowed integration states with optional error propagation."""

    def observe(mut self, time: Float64, state: List[Float64]) raises:
        ...


struct ObserverList[O: ODEObserver](ODEObserver, Sized):
    """Notify owned, possibly move-only observers in insertion order.

    Stop at the first error. Completed observers and the failing
    observer retain their effects. A list can itself be an observer.
    """

    var _items: List[Self.O]
    var _completed: Int

    def __init__(out self):
        """Start empty."""
        self._items = []
        self._completed = 0

    def __len__(self) -> Int:
        """Return the number of observers."""
        return len(self._items)

    def append(mut self, var observer: Self.O):
        """Take ownership at the end in amortized O(1)."""
        self._items.append(observer^)

    def __getitem__(
        ref self, index: Int
    ) raises StepError -> ref[self._items[0]] Self.O:
        """Borrow an observer until mutation, movement or destruction."""
        if index < 0 or index >= len(self):
            raise StepError.index_out_of_bounds()
        return self._items[index]

    def completed(self) -> Int:
        """Return the successful prefix length of the most recent call."""
        return self._completed

    def observe(mut self, time: Float64, state: List[Float64]) raises:
        """Visit each observer in order. Never retain the input list."""
        self._completed = 0
        for i in range(len(self)):
            self._items[i].observe(time, state)
            self._completed += 1


def _before(a: Float64, b: Float64, forward: Bool) -> Bool:
    return a < b if forward else a > b


def _run[
    grid: Bool, width: Int = 1
](
    mut solver: Dopri5,
    system: Some[def(Float64, List[Float64], mut List[Float64])],
    observer: Some[def(Float64, List[Float64]) raises],
    end: Float64,
    times: ImmSpan[Float64, _],
    step: Float64,
    absolute: Float64,
    relative: Float64,
    total: Int,
    between: Int,
) raises -> IntegrationReport:
    comptime assert width in (1, 2, 4, 8, 16), "invalid observation width"
    var budget = StepBudget(total, between)
    _check_tolerances(absolute, relative)
    if not isfinite(step) or step == 0:
        raise StepError.invalid_step()
    if not isfinite(end):
        raise StepError.nonfinite_input()
    var forward = step > 0
    var now = solver.time()
    if _before(end, now, forward):
        raise StepError.invalid_step()
    comptime if grid:
        var prev = now
        for t in times:
            if not isfinite(t):
                raise StepError.nonfinite_input()
            if _before(t, prev, forward):
                raise StepError.invalid_step()
            prev = t
    var report = IntegrationReport(
        IntegrationStatus.completed, now, step, 0, 0, 0, 0
    )
    comptime if grid:
        while (
            report.observations < len(times)
            and times[report.observations] == now
        ):
            observer(times[report.observations], solver._state)
            report.observations += 1
    else:
        observer(now, solver._state)
        report.observations += 1
    var sample = List[Float64]()
    while now != end:
        var proposal = report.next_step
        var target = now + proposal
        # Clip before rejecting an overflowing proposal. Use the
        # requested endpoint directly even if subtraction loses bits.
        if abs(proposal) >= abs(end - now) or _before(end, target, forward):
            target = end
        if target == now:
            report.status = IntegrationStatus.resolution_limit
            report.next_step = 0
            break
        if not isfinite(target) or not isfinite(target - now):
            raise StepError.arithmetic_failure()
        if not budget.consume():
            report.status = (
                IntegrationStatus.attempt_limit if budget.used()
                == total else IntegrationStatus.interval_limit
            )
            break
        var trial = solver._controlled_at(
            system, target, absolute, relative, report.attempts() > 0
        )
        report.evaluations += trial.evaluations
        report.next_step = trial.next_step
        if trial.status != StepStatus.accepted:
            report.rejected += 1
            if trial.status == StepStatus.resolution_limit:
                report.status = IntegrationStatus.resolution_limit
                break
            continue
        report.accepted += 1
        now = solver.time()
        report.time = now
        comptime if grid:
            # There is at least one requested time left until end.
            # Only interior samples require a dense extension.
            var i = report.observations
            if i < len(times) and _before(times[i], now, forward):
                var interval = DenseStep(solver)
                while i < len(times) and _before(times[i], now, forward):
                    interval._sample[width](times[i], sample)
                    observer(times[i], sample)
                    i += 1
            while i < len(times) and times[i] == now:
                observer(times[i], solver._state)
                i += 1
            if i > report.observations:
                report.observations = i
                budget.observed()
        else:
            observer(now, solver._state)
            report.observations += 1
            budget.observed()
    return report


def integrate_adaptive(
    mut solver: Dopri5,
    system: Some[def(Float64, List[Float64], mut List[Float64])],
    observer: Some[def(Float64, List[Float64]) raises],
    end: Float64,
    step: Float64,
    *,
    absolute_tolerance: Float64 = 1e-8,
    relative_tolerance: Float64 = 1e-8,
    max_attempts: Int = 100000,
    max_between: Int = 500,
) raises -> IntegrationReport:
    """Observe the start and each accepted step up to a finite endpoint.

    Require a nonzero signed proposal toward end. Keep the system
    deterministic during the call. Reuse its first derivative only
    within this run. Keep accepted endpoints on observer errors.
    O(attempts*n) work plus callbacks and O(1) extra space.
    """
    var empty = List[Float64]()
    return _run[False](
        solver,
        system,
        observer,
        end,
        empty,
        step,
        absolute_tolerance,
        relative_tolerance,
        max_attempts,
        max_between,
    )


def integrate_times[
    width: Int = 1
](
    mut solver: Dopri5,
    system: Some[def(Float64, List[Float64], mut List[Float64])],
    observer: Some[def(Float64, List[Float64]) raises],
    times: ImmSpan[Float64, _],
    step: Float64,
    *,
    absolute_tolerance: Float64 = 1e-8,
    relative_tolerance: Float64 = 1e-8,
    max_attempts: Int = 100000,
    max_between: Int = 500,
) raises -> IntegrationReport:
    """Observe exactly the finite monotone times, including repeats.

    Check every time before making a call. Integrate to the last
    requested time. Interpolate interior points with DenseStep.
    A failing observation can lie before the last accepted endpoint.
    Use the same step and system rules as integrate_adaptive.
    Group 1, 2, 4, 8 or 16 interior coordinates. The tail runs scalar.
    O((attempts+len(times))*n) work plus callbacks and O(n) scratch.
    """
    var end = times[len(times) - 1] if len(times) else solver.time()
    return _run[True, width](
        solver,
        system,
        observer,
        end,
        times,
        step,
        absolute_tolerance,
        relative_tolerance,
        max_attempts,
        max_between,
    )
