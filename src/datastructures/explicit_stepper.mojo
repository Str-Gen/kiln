"""Fixed-step Runge–Kutta and modified midpoint solvers."""
from std.collections import Array, ImmSpan
from std.math import isfinite
from .time_stepping import (
    StepError,
    _initial,
    _next_time,
    _evaluate,
    _all_finite,
)


enum ExplicitMethod(Equatable, ImplicitlyCopyable, Writable):
    """Fixed-step scheme for integrate_n_steps."""

    case rk4
    case modified_midpoint
    case cash_karp


def _check_substeps(n: Int) raises StepError:
    if n < 1 or n > 65535:
        raise StepError.invalid_budget()


struct ExplicitStepper[width: Int = 1](Copyable, Movable, Sized):
    """Own a finite binary64 state, accepted time and reusable stage buffers.

    Construction and copying cost O(n). Moves cost O(1). Mutating the
    solver invalidates borrowed state and error views. Use a derivative
    callback as for Dopri5. On failure keep the last accepted time and
    state. Callback effects remain visible. See docs/explicit-steps.md.
    """

    comptime Rates = Array[List[Float64], 6]
    var _state: List[Float64]
    var _time: Float64
    var _candidate: List[Float64]
    var _rates: Self.Rates
    var _error: List[Float64]
    var _estimated: Bool

    def __init__(
        out self, time: Float64, state: ImmSpan[Float64, _]
    ) raises StepError:
        """Copy the nonempty initial state and reject nonfinite inputs."""
        comptime assert Self.width in (1, 2, 4, 8, 16), "invalid stepper width"
        if not isfinite(time):
            raise StepError.nonfinite_input()
        self._time = time
        self._state = _initial(state)
        self._candidate = List[Float64](length=len(state), fill=0)
        self._error = List[Float64](length=len(state), fill=0)
        self._rates = Self.Rates(fill=List[Float64](length=len(state), fill=0))
        self._estimated = False

    def __len__(self) -> Int:
        """Return the number of components."""
        return len(self._state)

    def state(self) -> ImmSpan[Float64, origin_of(self._state[0])]:
        """Borrow the accepted state."""
        return self._state[:]

    def time(self) -> Float64:
        """Return the accepted clock."""
        return self._time

    def estimate(
        self,
    ) raises StepError -> ImmSpan[Float64, origin_of(self._error[0])]:
        """Borrow the last Cash–Karp fifth minus fourth order estimate.

        Raise no_trial before a successful Cash–Karp step and after
        another attempt. The estimate is a local error indicator.
        """
        if not self._estimated:
            raise StepError.no_trial()
        return self._error[:]

    @inline(.always)
    def _group[
        k: Int, //, w: Int, first: Int, error: Bool
    ](mut self, i: Int, h: Float64, weights: Array[Float64, k]):
        # SAFETY: the caller passes a full block of w components. All
        # participating slopes have just passed their length checks.
        comptime V = SIMD[DType.float64, w]
        # Store a row by its sum and the weights after the anchor.
        # This gives the anchor its exact weight on constant fields
        # and avoids large intermediate multiples of a common slope.
        var total: V
        comptime if error:
            var base = self._rates[0].unsafe_ptr().unsafe_load[width=w](i)
            total = V(0)
            comptime for j in range(k):
                var v = (
                    self._rates[first + j].unsafe_ptr().unsafe_load[width=w](i)
                )
                total = V(weights[j]).fma(v - base, total)
        else:
            var base = self._rates[first].unsafe_ptr().unsafe_load[width=w](i)
            total = V(weights[0]) * base
            comptime for j in range(1, k):
                var v = (
                    self._rates[first + j].unsafe_ptr().unsafe_load[width=w](i)
                )
                total = V(weights[j]).fma(v - base, total)
        comptime if error:
            self._error.unsafe_ptr().unsafe_store[width=w](i, V(h) * total)
        else:
            var y = self._state.unsafe_ptr().unsafe_load[width=w](i)
            self._candidate.unsafe_ptr().unsafe_store[width=w](
                i, V(h).fma(total, y)
            )

    def _mix[
        k: Int, //, first: Int = 0, error: Bool = False
    ](mut self, h: Float64, weights: Array[Float64, k]):
        var i = 0
        comptime if Self.width > 1:
            while i <= len(self) - Self.width:
                self._group[Self.width, first, error](i, h, weights)
                i += Self.width
        while i < len(self):
            self._group[1, first, error](i, h, weights)
            i += 1

    def _finish(
        mut self, target: Float64, estimated: Bool = False
    ) raises StepError:
        if not _all_finite[Self.width](self._candidate) or (
            estimated and not _all_finite[Self.width](self._error)
        ):
            raise StepError.arithmetic_failure()
        swap(self._candidate, self._state)
        self._time = target
        self._estimated = estimated

    def rk4(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        step: Float64,
    ) raises StepError -> Int:
        """Take one classical fourth-order step using four evaluations.

        Integrate over the representable endpoint difference. Return
        the number of evaluations. O(n) work plus the four callbacks.
        """
        self._estimated = False
        return self._rk4(system, _next_time(self._time, step))

    def _rk4(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        target: Float64,
    ) raises StepError -> Int:
        var h = target - self._time
        var mid = h.fma(0.5, self._time)
        _evaluate[Self.width](
            system, 1, self._time, self._state, self._rates[0]
        )
        var half: Array[Float64, 1] = [0.5]
        self._mix(h, half)
        _evaluate[Self.width](system, 2, mid, self._candidate, self._rates[1])
        var half2: Array[Float64, 1] = [0.5]
        self._mix[1](h, half2)
        _evaluate[Self.width](system, 3, mid, self._candidate, self._rates[2])
        var full: Array[Float64, 1] = [1]
        self._mix[2](h, full)
        _evaluate[Self.width](
            system, 4, target, self._candidate, self._rates[3]
        )
        var weights: Array[Float64, 4] = [1, 1.0 / 3, 1.0 / 3, 1.0 / 6]
        self._mix(h, weights)
        self._finish(target)
        return 4

    def modified_midpoint(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        step: Float64,
        substeps: Int = 2,
    ) raises StepError -> Int:
        """Use 1 to 65535 substeps and return substeps+1 evaluations.

        Advance with centered differences and a smoothed endpoint.
        O(n*substeps) work plus the calls.
        """
        self._estimated = False
        _check_substeps(substeps)
        return self._midpoint(system, _next_time(self._time, step), substeps)

    @inline(.always)
    def _pair[w: Int, phase: Int](mut self, i: Int, h: Float64):
        # SAFETY: all four buffers contain a full block of w components.
        # The older iterate is scratch, disjoint from the current one.
        comptime V = SIMD[DType.float64, w]
        var slope = self._rates[0].unsafe_ptr().unsafe_load[width=w](i)
        comptime if phase == 0:
            var y = self._state.unsafe_ptr().unsafe_load[width=w](i)
            self._rates[1].unsafe_ptr().unsafe_store[width=w](i, y)
            self._candidate.unsafe_ptr().unsafe_store[width=w](
                i, V(h).fma(slope, y)
            )
        else:
            var old = self._rates[1].unsafe_ptr().unsafe_load[width=w](i)
            comptime if phase == 1:
                self._rates[1].unsafe_ptr().unsafe_store[width=w](
                    i, V(2 * h).fma(slope, old)
                )
            else:
                var current = self._candidate.unsafe_ptr().unsafe_load[width=w](
                    i
                )
                var half = (old + current) * 0.5
                half = isfinite(half).select(half, old * 0.5 + current * 0.5)
                var result = V(h * 0.5).fma(slope, half)
                # Halving the smallest step directly would discard it.
                if abs(h) < 2.2250738585072014e-308:
                    result = V(h).fma(slope * 0.5, half)
                self._candidate.unsafe_ptr().unsafe_store[width=w](i, result)

    def _midpoint_update[phase: Int](mut self, h: Float64):
        var i = 0
        comptime if Self.width > 1:
            while i <= len(self) - Self.width:
                self._pair[Self.width, phase](i, h)
                i += Self.width
        while i < len(self):
            self._pair[1, phase](i, h)
            i += 1

    def _midpoint(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        target: Float64,
        count: Int,
    ) raises StepError -> Int:
        var h = (target - self._time) / Float64(count)
        if h == 0:
            raise StepError.no_progress()
        _evaluate[Self.width](
            system, 1, self._time, self._state, self._rates[0]
        )
        # A previous failed second stage can have resized this buffer.
        if len(self._rates[1]) != len(self):
            self._rates[1] = List[Float64](length=len(self), fill=0)
        self._midpoint_update[0](h)
        for j in range(1, count):
            var t = Float64(j).fma(h, self._time)
            if not isfinite(t):
                raise StepError.arithmetic_failure()
            _evaluate[Self.width](
                system, j + 1, t, self._candidate, self._rates[0]
            )
            self._midpoint_update[1](h)
            swap(self._candidate, self._rates[1])
        _evaluate[Self.width](
            system, count + 1, target, self._candidate, self._rates[0]
        )
        self._midpoint_update[2](h)
        self._finish(target)
        return count + 1

    def cash_karp(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        step: Float64,
    ) raises StepError -> Int:
        """Take a fifth-order step with an embedded fourth-order estimate.

        Return six evaluations and make the local estimate available.
        O(n) work plus the calls.
        """
        self._estimated = False
        return self._cash_karp(system, _next_time(self._time, step))

    def _cash_karp(
        mut self,
        system: Some[def(Float64, List[Float64], mut List[Float64])],
        target: Float64,
    ) raises StepError -> Int:
        var h = target - self._time
        _evaluate[Self.width](
            system, 1, self._time, self._state, self._rates[0]
        )
        var second: Array[Float64, 1] = [0.2]
        self._mix(h, second)
        _evaluate[Self.width](
            system, 2, h.fma(0.2, self._time), self._candidate, self._rates[1]
        )
        var third: Array[Float64, 2] = [0.3, 9.0 / 40]
        self._mix(h, third)
        _evaluate[Self.width](
            system, 3, h.fma(0.3, self._time), self._candidate, self._rates[2]
        )
        var fourth: Array[Float64, 3] = [0.6, -0.9, 1.2]
        self._mix(h, fourth)
        _evaluate[Self.width](
            system, 4, h.fma(0.6, self._time), self._candidate, self._rates[3]
        )
        var fifth: Array[Float64, 4] = [1, 2.5, -70.0 / 27, 35.0 / 27]
        self._mix(h, fifth)
        _evaluate[Self.width](
            system, 5, target, self._candidate, self._rates[4]
        )
        var sixth: Array[Float64, 5] = [
            0.875,
            175.0 / 512,
            575.0 / 13824,
            44275.0 / 110592,
            253.0 / 4096,
        ]
        self._mix(h, sixth)
        _evaluate[Self.width](
            system, 6, h.fma(0.875, self._time), self._candidate, self._rates[5]
        )
        var weights: Array[Float64, 6] = [
            1,
            0,
            250.0 / 621,
            125.0 / 594,
            0,
            512.0 / 1771,
        ]
        self._mix(h, weights)
        # Difference weights sum to zero. Subtract the initial slope
        # first so an exactly constant derivative gives zero error.
        var difference: Array[Float64, 4] = [
            250.0 / 621 - 18575.0 / 48384,
            125.0 / 594 - 13525.0 / 55296,
            -277.0 / 14336,
            512.0 / 1771 - 0.25,
        ]
        self._mix[2, True](h, difference)
        self._finish(target, True)
        return 6


def integrate_n_steps[
    width: Int, //
](
    mut solver: ExplicitStepper[width],
    system: Some[def(Float64, List[Float64], mut List[Float64])],
    observer: Some[def(Float64, List[Float64]) raises],
    step: Float64,
    count: Int,
    *,
    method: ExplicitMethod = ExplicitMethod.rk4,
    substeps: Int = 2,
) raises -> Float64:
    """Observe the start and each accepted state on a fixed signed grid.

    Compute times from the initial clock and the index. Reject stalled
    or nonfinite steps before evaluating the system. Keep earlier steps
    on error, including any step just reported to a failing observer.
    Return the final time. O(1) extra space and count step costs plus
    count+1 observer calls.
    """
    if count < 0:
        raise StepError.invalid_budget()
    if not isfinite(step) or step == 0:
        raise StepError.invalid_step()
    if method == ExplicitMethod.modified_midpoint:
        _check_substeps(substeps)
    var start = solver.time()
    observer(start, solver._state)
    for i in range(count):
        solver._estimated = False
        var target = Float64(i + 1).fma(step, start)
        var h = target - solver.time()
        if not isfinite(target) or not isfinite(h):
            raise StepError.arithmetic_failure()
        if h == 0 or (h > 0) != (step > 0):
            raise StepError.no_progress()
        if method == ExplicitMethod.rk4:
            _ = solver._rk4(system, target)
        elif method == ExplicitMethod.modified_midpoint:
            _ = solver._midpoint(system, target, substeps)
        else:
            _ = solver._cash_karp(system, target)
        observer(target, solver._state)
    return solver.time()
