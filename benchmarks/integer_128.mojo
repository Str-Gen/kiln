"""Saturating 128-bit arithmetic, rounded division and byte fields."""
from std.benchmark import keep
from std.collections import ImmSpan
from std.testing import assert_equal
from datastructures import (
    DivisionRounding,
    saturating_add,
    saturating_multiply,
    rounded_div_rem,
    integer_midpoint,
    swap_byte_order,
)
from timing import header, measure


def _draw(mut s: UInt64) -> UInt128:
    s = s * 6364136223846793005 + 1442695040888963407
    var u = UInt128(s) << 64
    s = s * 6364136223846793005 + 1442695040888963407
    return u | UInt128(s)


def _calculate[
    op: Int, w: Int
](a: ImmSpan[Int128, _], b: ImmSpan[Int128, _]) -> Int:
    var total = UInt64(0)
    var i = 0
    comptime for width in [w, 1]:
        while len(a) - i >= width:
            # SAFETY: both inputs have the same size and the block fits.
            var x = a.unsafe_ptr().unsafe_load[width=width](i)
            var y = b.unsafe_ptr().unsafe_load[width=width](i)
            var z: SIMD[.int128, width]
            comptime if op == 0:
                z = saturating_add(x, y)
            elif op == 1:
                z = saturating_multiply(x, y)
            else:
                z = integer_midpoint(x, y)
            total += z.cast[.uint64]().reduce_add()
            i += width
    return Int(total & 0x7FFFFFFF)


def _time[
    op: Int, w: Int
](name: StringSpan, a: ImmSpan[Int128, _], b: ImmSpan[Int128, _]):
    def run(i: Int) {a, b} -> Int:
        keep(a)
        return _calculate[op, w](a, b)

    measure(name, len(a), "kiln", max(4, 32768 // len(a)), run)


def _run(n: Int) raises:
    var s = UInt64(20261227)
    var a = List[Int128](capacity=n)
    var b = List[Int128](capacity=n)
    var bytes = List[UInt8](length=16 * n, fill=0)
    for i in range(n):
        var x = Int128(_draw(s))
        var y = Int128(_draw(s))
        if i % 3 == 0:
            x >>= 65
            y >>= 65
        elif i % 3 == 1:
            y >>= 56
        a.append(x)
        b.append(y | 1)
        bytes[16 * i] = UInt8(x)
        bytes[16 * i + 15] = UInt8(y)
    var left = ImmSpan(a)
    var right = ImmSpan(b)
    comptime for op in range(3):
        assert_equal(
            _calculate[op, 1](left, right), _calculate[op, 4](left, right)
        )
    _time[0, 1]("add", left, right)
    _time[0, 4]("add4", left, right)
    _time[1, 1]("mul", left, right)
    _time[1, 4]("mul4", left, right)
    _time[2, 1]("mid", left, right)
    _time[2, 4]("mid4", left, right)

    def divide(i: Int) {a, b} -> Int:
        var acc = UInt64(0)
        try:
            for j in range(len(a)):
                var q, r = rounded_div_rem(
                    a[j], b[j], DivisionRounding.nearest_even
                )
                acc += UInt64(q) ^ UInt64(r)
        except:
            return -1
        return Int(acc & 0x7FFFFFFF)

    def swap(i: Int) {mut bytes} -> Int:
        try:
            swap_byte_order[128, 4](bytes)
        except:
            return -1
        keep(bytes)
        return Int(bytes[0]) + Int(bytes[15])

    var reps = max(4, 32768 // n)
    measure("divide", n, "kiln", reps, divide)
    measure("swap", n, "kiln", reps, swap)


def main() raises:
    header()
    for n in [7, 65, 257, 4099]:
        _run(n)
