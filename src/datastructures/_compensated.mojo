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


struct _LaneTotals[width: Int]:
    """Accumulate independent columns, then merge both parts into a scalar."""

    var sums: SIMD[.float64, Self.width]
    var carry: SIMD[.float64, Self.width]

    def __init__(out self):
        self.sums = SIMD[.float64, Self.width](0)
        self.carry = SIMD[.float64, Self.width](0)

    @inline(.always)
    def add(mut self, x: SIMD[.float64, Self.width]):
        self.sums, self.carry = _compensated_add[Self.width](
            self.sums, self.carry, x
        )

    def merge_into(self, mut total: _Compensated):
        for lane in range(Self.width):
            total.add(self.sums[lane])
            total.add(self.carry[lane])
