"""Native time integration with checked trial states. See docs/time-stepping.md."""

from std.collections import ImmSpan
from std.math import isfinite, nan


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
        swap(self._state, self._candidate)
        swap(self._k1, self._k7)
        self._time = self._target
        self._pending = False
        self._ready = True
