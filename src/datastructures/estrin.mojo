"""Estrin polynomial evaluation at a single point or across a span."""

from std.bit import log2_floor
from std.collections import ImmSpan
from std.math import isfinite
from .polynomial import PolynomialRing


def estrin_evaluate[
    n: Int, //, R: PolynomialRing
](coefficients: Array[R.Value, n], x: R.Value) raises -> R.Value:
    """Evaluate low-order-first coefficients by grouped powers of x.

    The arithmetic policy validates every input, including x for n = 0.
    Return zero for the empty array. No input mutation. O(n+1) operations
    and temporary coefficients, with O(log(n+1)) arithmetic depth.
    """
    R.validate()
    var power = R.normalize(x)
    comptime if n == 0:
        return R.zero()
    elif n == 1:
        return R.normalize(coefficients[0])
    else:
        var work = Array[R.Value, n // 2 + n % 2](fill=R.zero())
        for i in range(n // 2):
            var a = R.normalize(coefficients[2 * i])
            var b = R.normalize(coefficients[2 * i + 1])
            work[i] = R.add(a, R.multiply(b, power))
        comptime if n % 2:
            work[n // 2] = R.normalize(coefficients[n - 1])
        # Each level halves the number of blocks and doubles their degree
        # spacing. No square is computed after the final reduction.
        comptime for level in range(log2_floor(n - 1)):
            comptime active = 1 + ((n - 1) >> (level + 1))
            power = R.multiply(power, power)
            for i in range(active // 2):
                var term = R.multiply(work[2 * i + 1], power)
                work[i] = R.add(work[2 * i], term)
            comptime if active % 2:
                work[active // 2] = work[active - 1].copy()
        return work[0].copy()


@inline(.always)
def _float_block[
    n: Int, //, width: Int
](a: Array[Float64, n], x: SIMD[.float64, width]) raises -> SIMD[
    .float64, width
]:
    comptime Vec = SIMD[.float64, width]
    if not isfinite(x).reduce_and():
        raise Error("nonfinite evaluation point")
    comptime if n == 0:
        return Vec(0)
    elif n == 1:
        return Vec(0) if a[0] == 0 else Vec(a[0])
    else:
        var work = Array[Vec, n // 2 + n % 2](fill=0)
        # Keep small reduction levels in registers. Larger levels use a
        # loop to bound generated code even for a long coefficient array.
        comptime first = n // 2 if n // 2 <= 64 else 1
        for start in range(0, n // 2, first):
            comptime for lane in range(first):
                var i = start + lane
                work[i] = Vec(a[2 * i]) + Vec(a[2 * i + 1]) * x
        comptime if n % 2:
            work[n // 2] = Vec(a[n - 1])
        var power = x
        comptime for level in range(log2_floor(n - 1)):
            comptime active = 1 + ((n - 1) >> (level + 1))
            power *= power
            comptime pairs = active // 2
            comptime step = pairs if pairs <= 64 else 1
            for start in range(0, pairs, step):
                comptime for lane in range(step):
                    var i = start + lane
                    work[i] = work[2 * i] + work[2 * i + 1] * power
            comptime if active % 2:
                work[active // 2] = work[active - 1]
        # All intermediate results flow into the final sum by multiplication
        # and addition only. Neither operation can turn an infinity or NaN
        # back into a finite value under the required IEEE arithmetic.
        var value = work[0]
        if not isfinite(value).reduce_and():
            raise Error("nonfinite polynomial result")
        return value.eq(0).select(Vec(0), value)


def estrin_evaluate_many[
    n: Int, //, width: Int = 1
](coefficients: Array[Float64, n], points: ImmSpan[Float64, _]) raises -> List[
    Float64
]:
    """Evaluate one Float64 polynomial at each point in original order.

    Require finite coefficients, points and intermediates. Use separate
    multiplication and addition. Empty coefficients give zeros. An empty
    span still validates the coefficients. Return a fresh list and retain
    no borrows. O((n+1)*(m+1)) scalar work for m points, O(m) output
    and O((n+1)*width) scratch. Width one is the scalar implementation.
    """
    comptime assert (
        width > 0 and (width & (width - 1)) == 0
    ), "Estrin width must be a positive power of two"
    for a in coefficients:
        if not isfinite(a):
            raise Error("nonfinite polynomial coefficient")
    var result = List[Float64](length=len(points), fill=0)
    var end = len(points) - len(points) % width
    var src = points.unsafe_ptr()
    var dst = result.unsafe_ptr()
    for i in range(0, end, width):
        # SAFETY: i + width <= end, scalar alignment on both spans. The
        # result owns initialized storage even if the arithmetic raises.
        var x = src.unsafe_load[width=width](i)
        dst.unsafe_store[width=width](i, _float_block[width](coefficients, x))
    for i in range(end, len(points)):
        result[i] = _float_block[1](coefficients, points[i])
    return result^
