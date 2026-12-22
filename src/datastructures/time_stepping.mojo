"""Native time integration with checked trial states. See docs/time-stepping.md."""

from std.collections import ImmSpan
from std.math import isfinite, nan, nextafter, inf, pow


union StepError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid integration inputs or a failed evaluation. Stages are one based.
    """

    case empty_state()
    case nonfinite_input()
    case invalid_step()
    case no_progress()
    case arithmetic_failure()
    case invalid_derivative(Int)
    case no_trial()
    case invalid_tolerance()
    case invalid_budget()


enum StepStatus(Equatable, ImplicitlyCopyable, Writable):
    """Only accepted commits a new state. Exhaustion leaves a retry proposal."""

    case accepted
    case exhausted
    case resolution_limit


@fieldwise_init
struct ControlledStep(ImplicitlyCopyable):
    """Report one controlled advance or the last failed attempt.

    step is the actual signed time difference tried. next_step is
    the signed proposal, zero if no shorter distinct endpoint was found.
    error_ratio is the final maximum scaled estimate (possibly infinity).
    attempts and evaluations count all trials and system calls here.
    """

    var status: StepStatus
    var step: Float64
    var next_step: Float64
    var error_ratio: Float64
    var attempts: Int
    var evaluations: Int


def _smaller(
    t: Float64, target: Float64, h: Float64, ratio: Float64
) -> Float64:
    var factor = Float64(0.2)
    if isfinite(ratio):
        factor = max(factor, Float64(0.9) * pow(ratio, Float64(-1) / 3))
    var proposed = h * factor
    # Clamp to the interior in floating-point time. The ordinary
    # controller can round back to either endpoint.
    var endpoint = t + proposed
    if endpoint == target:
        proposed = nextafter(target, t) - t
    elif endpoint == t:
        proposed = nextafter(t, target) - t
    endpoint = t + proposed
    if endpoint == t or abs(endpoint - t) >= abs(h):
        return 0
    return proposed


def _larger(h: Float64, ratio: Float64) -> Float64:
    if ratio >= 0.5:
        return h
    var safe = max(ratio, Float64(1) / 3125)
    var proposed = h * (Float64(0.9) * pow(safe, Float64(-1) / 5))
    return proposed if isfinite(proposed) else h


def _rate_term(relative: Float64, dt: Float64, rate: Float64) -> Float64:
    # Pair extremes so a very small coefficient can compensate a
    # large time or derivative before the last multiplication.
    var small = min(relative, dt)
    var large = max(relative, dt)
    if rate < small:
        return (large * rate) * small
    if rate > large:
        return (small * rate) * large
    return (small * large) * rate


def _next_time(t: Float64, h: Float64) raises StepError -> Float64:
    if h == 0 or not isfinite(h):
        raise StepError.invalid_step()
    var target = t + h
    if target == t:
        raise StepError.no_progress()
    if not isfinite(target) or not isfinite(target - t):
        raise StepError.arithmetic_failure()
    return target


def _initial(data: ImmSpan[Float64, _]) raises StepError -> List[Float64]:
    if len(data) == 0:
        raise StepError.empty_state()
    var result = List[Float64](capacity=len(data))
    for value in data:
        if not isfinite(value):
            raise StepError.nonfinite_input()
        result.append(value)
    return result^


def _evaluate(
    system: Some[def(Float64, List[Float64], mut List[Float64])],
    stage: Int,
    t: Float64,
    y: List[Float64],
    mut dy: List[Float64],
) raises StepError:
    # A previous failing callback may have changed the buffer length.
    if len(dy) != len(y):
        dy = List[Float64](length=len(y), fill=0)
    for i in range(len(y)):
        if not isfinite(y[i]):
            raise StepError.arithmetic_failure()
        dy[i] = nan[.float64]()
    system(t, y, dy)
    if len(dy) != len(y):
        raise StepError.invalid_derivative(stage)
    for value in dy:
        if not isfinite(value):
            raise StepError.invalid_derivative(stage)


struct Dopri5(Copyable, Movable, Sized):
    """Embedded Dormand–Prince 5(4) steps for a nonempty binary64 system.

    Own the accepted state and reusable stage, trial and error buffers.
    Copies are independent and cost O(n). Moves cost O(1). Read-only
    spans borrow the solver until its next mutation, move or destruction.
    """

    var _time: Float64
    var _state: List[Float64]
    var _target: Float64
    var _candidate: List[Float64]
    var _estimate: List[Float64]
    var _k1: List[Float64]
    var _k2: List[Float64]
    var _k3: List[Float64]
    var _k4: List[Float64]
    var _k5: List[Float64]
    var _k6: List[Float64]
    var _k7: List[Float64]
    var _pending: Bool
    var _ready: Bool

    def __init__(
        out self, time: Float64, state: ImmSpan[Float64, _]
    ) raises StepError:
        """Copy finite initial data. Require a finite clock. O(n) time and space.
        """
        if not isfinite(time):
            raise StepError.nonfinite_input()
        self._time = time
        self._state = _initial(state)
        self._target = time
        self._candidate = List[Float64](length=len(state), fill=0)
        self._estimate = List[Float64](length=len(state), fill=0)
        self._k1 = List[Float64](length=len(state), fill=0)
        self._k2 = List[Float64](length=len(state), fill=0)
        self._k3 = List[Float64](length=len(state), fill=0)
        self._k4 = List[Float64](length=len(state), fill=0)
        self._k5 = List[Float64](length=len(state), fill=0)
        self._k6 = List[Float64](length=len(state), fill=0)
        self._k7 = List[Float64](length=len(state), fill=0)
        self._pending = False
        self._ready = False

    def __len__(self) -> Int:
        """Return the state dimension in O(1)."""
        return len(self._state)

    def time(self) -> Float64:
        """Return the accepted clock in O(1)."""
        return self._time

    def state(self) -> ImmSpan[Float64, origin_of(self._state[0])]:
        """Borrow the accepted state in O(1)."""
        return self._state[:]

    def _require_trial(self) raises StepError:
        if not self._pending:
            raise StepError.no_trial()

    def trial_time(self) raises StepError -> Float64:
        """Return a successful pending trial's endpoint or raise no_trial. O(1).
        """
        self._require_trial()
        return self._target

    def trial_state(
        self,
    ) raises StepError -> ImmSpan[Float64, origin_of(self._candidate[0])]:
        """Borrow the pending fifth-order solution or raise no_trial. O(1)."""
        self._require_trial()
        return self._candidate[:]

    def estimate(
        self,
    ) raises StepError -> ImmSpan[Float64, origin_of(self._estimate[0])]:
        """Borrow the pending fifth minus fourth order estimates in O(1).

        Raise no_trial if none is pending. This is a local indicator,
        not a bound on either the local or the accumulated error.
        """
        self._require_trial()
        return self._estimate[:]

    def trial(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        step: Float64,
        *,
        reuse_derivative: Bool = False,
    ) raises StepError -> Int:
        """Replace the pending trial without changing the accepted time or state.

        Require a finite nonzero signed step and a distinct finite clock
        endpoint. Integrate over the representable endpoint difference.
        The borrowed system(t,y,dy) must fill every dy entry with a finite
        derivative without resizing. Its effects persist on failure. Set
        reuse_derivative only for an unchanged system at the same state.
        Return the number of calls (seven, six on a cache hit). Reject
        nonfinite stages, estimates or outputs with no pending trial.
        O(n) work plus calls, O(1) scratch beyond the owned buffers.
        """
        self._pending = False
        self._target = _next_time(self._time, step)
        var h = self._target - self._time
        var reuse = reuse_derivative and self._ready
        if not reuse:
            self._ready = False
            _evaluate(system, 1, self._time, self._state, self._k1)
            self._ready = True

        # Each row of the tableau sums to its node. Use differences
        # from k1 so constant derivatives have no embedded residual.
        for i in range(len(self)):
            self._candidate[i] = h.fma(self._k1[i] / 5, self._state[i])
        _evaluate(
            system,
            2,
            h.fma(Float64(1) / 5, self._time),
            self._candidate,
            self._k2,
        )
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (Float64(3) / 10) * k + (Float64(9) / 40) * (
                self._k2[i] - k
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(
            system,
            3,
            h.fma(Float64(3) / 10, self._time),
            self._candidate,
            self._k3,
        )
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (
                (Float64(4) / 5) * k
                - (Float64(56) / 15) * (self._k2[i] - k)
                + (Float64(32) / 9) * (self._k3[i] - k)
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(
            system,
            4,
            h.fma(Float64(4) / 5, self._time),
            self._candidate,
            self._k4,
        )
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (
                (Float64(8) / 9) * k
                - (Float64(25360) / 2187) * (self._k2[i] - k)
                + (Float64(64448) / 6561) * (self._k3[i] - k)
                - (Float64(212) / 729) * (self._k4[i] - k)
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(
            system,
            5,
            h.fma(Float64(8) / 9, self._time),
            self._candidate,
            self._k5,
        )
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (
                k
                - (Float64(355) / 33) * (self._k2[i] - k)
                + (Float64(46732) / 5247) * (self._k3[i] - k)
                + (Float64(49) / 176) * (self._k4[i] - k)
                - (Float64(5103) / 18656) * (self._k5[i] - k)
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(system, 6, self._target, self._candidate, self._k6)
        for i in range(len(self)):
            var k = self._k1[i]
            var slope = (
                k
                + (Float64(500) / 1113) * (self._k3[i] - k)
                + (Float64(125) / 192) * (self._k4[i] - k)
                - (Float64(2187) / 6784) * (self._k5[i] - k)
                + (Float64(11) / 84) * (self._k6[i] - k)
            )
            self._candidate[i] = h.fma(slope, self._state[i])
        _evaluate(system, 7, self._target, self._candidate, self._k7)
        for i in range(len(self)):
            var k = self._k1[i]
            var err = (
                (Float64(500) / 1113 - Float64(7571) / 16695)
                * (self._k3[i] - k)
                + (Float64(125) / 192 - Float64(393) / 640) * (self._k4[i] - k)
                + (Float64(92097) / 339200 - Float64(2187) / 6784)
                * (self._k5[i] - k)
                + (Float64(11) / 84 - Float64(187) / 2100) * (self._k6[i] - k)
                - (self._k7[i] - k) / 40
            )
            self._estimate[i] = h * err
            if not isfinite(self._estimate[i]):
                raise StepError.arithmetic_failure()
        self._pending = True
        return 6 if reuse else 7

    def accept(mut self) raises StepError:
        """Commit a pending trial unconditionally and cache its endpoint slope.

        O(1) swaps. Raise no_trial without changes unless a trial is pending.
        """
        self._require_trial()
        self._commit_trial()

    def _commit_trial(mut self):
        swap(self._state, self._candidate)
        swap(self._k1, self._k7)
        self._time = self._target
        self._pending = False
        self._ready = True

    def _ratio(
        self, h: Float64, absolute: Float64, relative: Float64
    ) raises StepError -> Float64:
        var ratio = Float64(0)
        for i in range(len(self)):
            var error = abs(self._estimate[i])
            if not error:
                continue
            var scale = (
                absolute
                + relative * abs(self._state[i])
                + _rate_term(relative, abs(h), abs(self._k1[i]))
            )
            if not isfinite(scale):
                raise StepError.arithmetic_failure()
            if scale == 0:
                return inf[.float64]()
            ratio = max(ratio, error / scale)
        return ratio

    def controlled_step(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        step: Float64,
        *,
        absolute_tolerance: Float64 = 1e-8,
        relative_tolerance: Float64 = 1e-8,
        max_retries: Int = 8,
        reuse_derivative: Bool = False,
    ) raises StepError -> ControlledStep:
        """Try one signed step and at most max_retries shorter attempts.

        Clear any pending trial. Require finite nonnegative tolerances,
        at least one positive and relative at most one. Require a retry
        count in 0..Int.max//7-1. See trial for step and callback rules.
        The system must stay unchanged over retries, which reuse k1.
        Reuse across calls also requires explicit reuse_derivative=True.

        Commit iff the maximum absolute embedded error divided by
        atol+rtol*(abs(state)+abs(h*initial derivative)) is at most
        one. Count zero over zero as zero. Preserve the accepted time
        and state on exhaustion, resolution limit or error. System
        effects persist. O(attempts*n) work plus at most 7 calls per
        attempt and O(1) scratch beyond the solver.
        """
        self._pending = False
        if (
            not isfinite(absolute_tolerance)
            or not isfinite(relative_tolerance)
            or absolute_tolerance < 0
            or relative_tolerance < 0
            or relative_tolerance > 1
            or (absolute_tolerance == 0 and relative_tolerance == 0)
        ):
            raise StepError.invalid_tolerance()
        if max_retries < 0 or max_retries >= Int.max // 7:
            raise StepError.invalid_budget()
        var proposal = step
        var attempted = 0
        var calls = 0
        while True:
            calls += self.trial(
                system,
                proposal,
                reuse_derivative=attempted > 0 or reuse_derivative,
            )
            attempted += 1
            self._pending = False
            var h = self._target - self._time
            var ratio = self._ratio(h, absolute_tolerance, relative_tolerance)
            if ratio <= 1:
                self._commit_trial()
                return ControlledStep(
                    StepStatus.accepted,
                    h,
                    _larger(h, ratio),
                    ratio,
                    attempted,
                    calls,
                )
            proposal = _smaller(self._time, self._target, h, ratio)
            if proposal == 0:
                return ControlledStep(
                    StepStatus.resolution_limit, h, 0, ratio, attempted, calls
                )
            if attempted > max_retries:
                return ControlledStep(
                    StepStatus.exhausted, h, proposal, ratio, attempted, calls
                )
