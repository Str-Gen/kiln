"""Time scalar pairs and lane drains with both padding and output allocation."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.testing import assert_equal

from datastructures import (
    LanePairTransform,
    StridedView,
    padded_zip,
    padded_zip_lanes,
)
from value_timing import header, measure


@fieldwise_init
struct _Mix(LanePairTransform):
    comptime Left = DType.int32
    comptime Right = DType.int32
    comptime Output = DType.int32

    def apply[
        w: Int
    ](self, a: SIMD[.int32, w], b: SIMD[.int32, w]) -> SIMD[.int32, w]:
        return a * 3 + b


def _emit[
    w: Int
](left: StridedView[Int32, _], right: StridedView[Int32, _]) raises -> List[
    Int32
]:
    var pairs = padded_zip(
        left, right, left_fill=Int32(13), right_fill=Int32(97)
    )
    comptime if w == 0:
        var output = List[Int32](capacity=len(pairs))
        for a, b in pairs:
            output.append(a * 3 + b)
        return output^
    else:
        var it = padded_zip_lanes[w](pairs, _Mix())
        return it.collect()


def _case(n: Int, mode: Int) raises:
    comptime widths = [0, 1, 4, 8, 16, 32, 64]
    comptime variants = len(widths)
    var x = List[Int32](capacity=n + 1)
    var y = List[Int32](capacity=n + 3)
    for i in range(n + 1):
        x.append(Int32(i * 19))
    for j in range(n + 3):
        y.append(Int32(j * 7))
    var l = n // 3 if mode == 2 else (0 if mode == 3 else n)
    var r = n - 3 if mode == 1 else (n // 3 if mode == 4 else n)
    var left = StridedView(ImmSpan(x)[1 : l + 1], 1)
    if mode == 4:
        left = left.reversed()
    var right = StridedView(ImmSpan(y)[3 : r + 3], 1)
    var expected = List[Int32](capacity=n)
    for i in range(n):
        var a = left[i] if i < l else Int32(13)
        var b = right[i] if i < r else Int32(97)
        expected.append(a * 3 + b)
    comptime for w in widths:
        assert_equal(_emit[w](left, right), expected)
    for sample in range(-2, 7):
        for turn in range(variants):
            comptime for j in range(variants):
                if (turn + sample + 2) % variants == j:
                    comptime w = widths[j]

                    def run() raises {left, right, n} -> UInt64:
                        var result = _emit[w](black_box(left), right)
                        keep(result)
                        return (
                            UInt64(len(result))
                            + UInt64(result[0])
                            + UInt64(result[n // 2])
                            + UInt64(result[n - 1])
                        )

                    measure(
                        mode, n, w, sample, run, repetitions=max(2, 512 // n)
                    )


def main() raises:
    header()
    for n in [7, 65, 4099, 65539, 1048583]:
        for mode in range(5):
            _case(n, mode)
