"""Evaluate independent scalar functions on bounded blocks of Float64 points."""

from std.math import isfinite


trait SIMDRealFunction:
    """Evaluate independent points without side effects.

    Implement width one for scalar tails. All lanes must follow the
    same scalar function. A group can repeat a live point to fill an
    inactive lane. No value from another lane may affect the result.
    """

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        ...


def _fill_samples[
    width: Int, size: Int
](f: Some[SIMDRealFunction], mut a: Array[Float64, size], count: Int) -> Bool:
    """Replace the first count valid points in place. Stop at a bad group."""
    var i = 0
    comptime if width > 1 and width <= size:
        var ptr = a.unsafe_ptr()
        while i <= count - width:
            # SAFETY: callers supply 0 <= count <= size. Read every
            # point of the complete group before writing any results.
            var y = f.evaluate[width](
                ptr.unsafe_load[width=width, alignment=8](i)
            )
            if not isfinite(y).reduce_and():
                return False
            ptr.unsafe_store[width=width, alignment=8](i, y)
            i += width
    while i < count:
        var y = f.evaluate[1](a[i])
        if not isfinite(y):
            return False
        a[i] = y
        i += 1
    return True
