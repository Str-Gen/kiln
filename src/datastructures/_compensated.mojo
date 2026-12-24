"""Compensated sums of bounded Float64 terms shared by numeric modules."""


@inline(.always)
def _compensated_add[
    width: Int
](
    total: SIMD[.float64, width],
    carry: SIMD[.float64, width],
    x: SIMD[.float64, width],
) -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
    # Recover the rounding error using the larger term first in each lane.
    var next = total + x
    var delta = (
        abs(total).ge(abs(x)).select((total - next) + x, (x - next) + total)
    )
    return next, carry + delta


struct _Compensated:
    var _sum: Float64
    var _error: Float64

    def __init__(out self):
        self._sum = 0
        self._error = 0

    def add(mut self, x: Float64):
        self._sum, self._error = _compensated_add[1](self._sum, self._error, x)

    def value(self) -> Float64:
        return self._sum + self._error
