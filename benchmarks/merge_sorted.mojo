"""Stable merge on chunked, interleaved, tied and irregular inputs."""
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from datastructures import merge_sorted
from timing import header, measure


def _sample[
    width: Int
](left: ImmSpan[Int, _], right: ImmSpan[Int, _], mode: Int):
    def operation(_iteration: Int) {left, right} -> Int:
        var values: List[Int]
        comptime if width == 0:
            values = merge_sorted(black_box(left), right)
        else:
            values = merge_sorted[width](black_box(left), right)
        keep(values)
        return (
            len(values)
            + values[0]
            + values[len(values) // 2]
            + values[len(values) - 1]
        )

    measure(
        String(mode),
        len(left),
        String(width),
        max(2, 32768 // len(left)),
        operation,
    )


def _side(n: Int, s: Int, mode: Int) -> List[Int]:
    var a = List[Int](capacity=n)
    var state = UInt64(20261224 + s)
    var x = 0
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        x += Int(state >> 61)
        if mode == 0:
            a.append(i + n * s)
        elif mode == 1:
            a.append(2 * i + s)
        elif mode == 2:
            a.append(i // (s + 2))
        elif mode == 4 and s:
            a.append(x * 31)
        else:
            a.append(x)
    return a^


def main():
    header()
    for n in [7, 33, 257, 4099, 65539]:
        for mode in range(5):
            var left = _side(n, 0, mode)
            var right = _side(max(1, n // 31) if mode == 4 else n, 1, mode)
            comptime for width in [0, 1, 2, 4, 8, 16]:
                _sample[width](left, right, mode)
