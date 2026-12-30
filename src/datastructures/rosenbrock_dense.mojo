"""Owned Rosenbrock continuous extensions. See docs/rosenbrock-control.md."""

from std.collections import Array
from std.math import isfinite
from .stiff_stepper import StiffStepper
from .time_stepping import StepError


struct RosenbrockDenseStep(Copyable, Movable, Sized):
    """Own both endpoints and two coefficients per component.

    Sample the cubic or its time derivative without further callbacks.
    Copy O(n), move O(1). Sampling never mutates the interval.
    """

    var _start: Float64
    var _end: Float64
    var _left: List[Float64]
    var _right: List[Float64]
    var _constant: List[Float64]
    var _linear: List[Float64]

    def __init__[
        width: Int
    ](out self, solver: StiffStepper[width]) raises StepError:
        """Snapshot a pending or accepted Rosenbrock step in O(n) work and space.

        Raise no_interval without a valid estimate and arithmetic_failure
        on nonfinite coefficients. Preserve the solver on either outcome.
        """
        if not solver._estimated:
            raise StepError.no_interval()
        var c: Array[Float64, 5] = [
            10.12623508344586,
            -7.487995877610167,
            -34.80091861555747,
            -7.992771707568823,
            1.025137723295662,
        ]
        var d: Array[Float64, 5] = [
            -0.6762803392801253,
            6.087714651680015,
            16.43084320892478,
            24.76722511418386,
            -6.594389125716872,
        ]
        var constant = List[Float64](length=len(solver), fill=0)
        var linear = List[Float64](length=len(solver), fill=0)
        var i = 0
        comptime for w in [width, 1]:
            comptime V = SIMD[DType.float64, w]
            while len(solver) - i >= w:
                # SAFETY: all five solved stages and both outputs hold
                # a complete group starting at i. No borrow escapes.
                var a = V(0)
                var b = V(0)
                comptime for k in range(5):
                    var g = (
                        solver._stages[k].unsafe_ptr().unsafe_load[width=w](i)
                    )
                    a = g.fma(V(c[k]), a)
                    b = g.fma(V(d[k]), b)
                if not (isfinite(a) & isfinite(b)).reduce_and():
                    raise StepError.arithmetic_failure()
                constant.unsafe_ptr().unsafe_store[width=w](i, a)
                linear.unsafe_ptr().unsafe_store[width=w](i, b)
                i += w
        if solver._pending:
            self._start = solver._time
            self._end = solver._other_time
            self._left = solver._state.copy()
            self._right = solver._candidate.copy()
        else:
            self._start = solver._other_time
            self._end = solver._time
            self._left = solver._candidate.copy()
            self._right = solver._state.copy()
        self._constant = constant^
        self._linear = linear^

    def __len__(self) -> Int:
        """Return the number of components in O(1)."""
        return len(self._left)

    def start_time(self) -> Float64:
        """Return the original clock in O(1). It can exceed end_time."""
        return self._start

    def end_time(self) -> Float64:
        """Return the step endpoint in O(1)."""
        return self._end

    def _check(self, t: Float64) raises StepError:
        if (
            not isfinite(t)
            or t < min(self._start, self._end)
            or t > max(self._start, self._end)
        ):
            raise StepError.outside_interval()

    @inline(.always)
    def _sample[
        w: Int, slope: Bool
    ](self, t: Float64, i: Int) raises StepError -> SIMD[DType.float64, w]:
        # SAFETY: queries check the time and a complete interval of w
        # component indices. All four lists have the same fixed length.
        comptime V = SIMD[DType.float64, w]
        var h = self._end - self._start
        var u = (t - self._start) / h
        var v = (self._end - t) / h
        var a = self._left.unsafe_ptr().unsafe_load[width=w](i)
        var b = self._right.unsafe_ptr().unsafe_load[width=w](i)
        var c = self._constant.unsafe_ptr().unsafe_load[width=w](i)
        var d = self._linear.unsafe_ptr().unsafe_load[width=w](i)
        var result: V
        comptime if slope:
            var dc = V(v - u)
            var dd = V(u * (2 * v - u))
            var numerator = c.fma(dc, d.fma(dd, b - a))
            if not isfinite(numerator).reduce_and():
                # Avoid overflow in a wide difference or unscaled sum.
                var scaled = c.fma(
                    dc * 0.125, d.fma(dd * 0.125, b * 0.125 - a * 0.125)
                )
                # Restore the numerator for short steps. Dividing a
                # subnormal time difference by eight could erase it.
                var retry = scaled / V(h * 0.125) if abs(h) > 1 else (
                    scaled * 8
                ) / V(h)
                result = isfinite(numerator).select(numerator / V(h), retry)
            else:
                result = numerator / V(h)
        else:
            # Interpolate from the nearer endpoint. An overflowing
            # difference requires the convex form instead.
            var start = a if u <= v else b
            var finish = b if u <= v else a
            var delta = finish - start
            var base = isfinite(delta).select(
                delta.fma(V(min(u, v)), start), a * V(v) + b * V(u)
            )
            result = c.fma(V(u * v), d.fma(V(u * u * v), base))
        if not isfinite(result).reduce_and():
            raise StepError.arithmetic_failure()
        return result

    def component(self, t: Float64, index: Int) raises StepError -> Float64:
        """Evaluate in O(1). Check index first, then finite time in range.

        Return exact stored endpoints. Reject nonfinite arithmetic.
        """
        if index < 0 or index >= len(self):
            raise StepError.index_out_of_bounds()
        self._check(t)
        if t == self._start:
            return self._left[index]
        if t == self._end:
            return self._right[index]
        return self._sample[1, False](t, index)

    def component_derivative(
        self, t: Float64, index: Int
    ) raises StepError -> Float64:
        """Differentiate the cubic in O(1) with the same checks as component."""
        if index < 0 or index >= len(self):
            raise StepError.index_out_of_bounds()
        self._check(t)
        return self._sample[1, True](t, index)

    def _vector[
        width: Int, slope: Bool
    ](self, t: Float64) raises StepError -> List[Float64]:
        comptime assert width in (1, 2, 4, 8, 16), "invalid dense step width"
        self._check(t)
        comptime if not slope:
            if t == self._start:
                return self._left.copy()
            if t == self._end:
                return self._right.copy()
        var result = List[Float64](length=len(self), fill=0)
        var i = 0
        comptime for w in [width, 1]:
            while len(self) - i >= w:
                var lanes = self._sample[w, slope](t, i)
                # SAFETY: the next w entries fit in the owned output.
                result.unsafe_ptr().unsafe_store[width=w](i, lanes)
                i += w
        return result^

    def value[
        width: Int = 1
    ](self, t: Float64) raises StepError -> List[Float64]:
        """Own all components in O(n) work and space. Same time checks as component.

        Widths 1, 2, 4, 8 and 16 agree and return exact endpoints.
        """
        return self._vector[width, False](t)

    def derivative[
        width: Int = 1
    ](self, t: Float64) raises StepError -> List[Float64]:
        """Own all cubic slopes in O(n) work and space with value's checks."""
        return self._vector[width, True](t)
