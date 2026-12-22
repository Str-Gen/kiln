"""Sorted and grouped data workloads with untimed full-result checks."""

from std.benchmark import black_box
from std.collections import ImmSpan
from std.sys import simd_width_of
from std.testing import assert_equal
from datastructures import first_mismatch, last_mismatch, unsorted_interval
from timing import header, measure


def _find_interval[
    width: Int
](data: ImmSpan[Int, _], expected: Tuple[Int, Int], label: StringSpan) raises:
    assert_equal(unsorted_interval[width=width](data), expected)

    def operation(i: Int) {data} -> Int:
        var (left, right) = unsorted_interval[width=width](black_box(data))
        return 3 * left + right

    var n = len(data)
    measure(
        label,
        n,
        "scalar" if width == 1 else "native",
        max(4, min(65536, 1048576 // n)),
        operation,
    )


def _interval(n: Int, pattern: Int, label: StringSpan) raises:
    var data: List[Int] = [Int.max]
    var state = UInt64(20261222)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if pattern == 3:
            data.append(Int(state >> 56))
        elif pattern == 2:
            data.append(n - i)
        else:
            data.append(i)
    if pattern == 1:
        data[n // 2 + 1] = n // 2 + 1
        data[n // 2 + 2] = n // 2
    var expected = data.copy()
    sort[stable=True](Span(expected)[1:])
    var start = first_mismatch(Span(data)[1:], Span(expected)[1:]).or_else(0)
    var end = last_mismatch(Span(data)[1:], Span(expected)[1:]).or_else(-1) + 1
    comptime for width in [1, simd_width_of[Int]()]:
        _find_interval[width](Span(data)[1:], (start, end), label)


def main() raises:
    header()
    for n in [3, 17, 64, 257, 4099, 65539, 1048579]:
        _interval(n, 0, "sorted")
        _interval(n, 1, "adjacent")
        _interval(n, 2, "reverse")
        _interval(n, 3, "ties")
