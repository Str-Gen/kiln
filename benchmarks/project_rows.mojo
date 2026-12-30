"""Time bounded projection to an existing disjoint unaligned output."""

from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from std.testing import assert_equal
from datastructures import (
    LaneTripleTransform,
    padded_zip_three,
    project_rows_into,
    project_three_into,
)
from value_timing import header, measure


@fieldwise_init
struct _Mix(LaneTripleTransform):
    comptime First = DType.int32
    comptime Second = DType.int32
    comptime Third = DType.int32
    comptime Output = DType.int32

    def apply[
        w: Int
    ](self, a: SIMD[.int32, w], b: SIMD[.int32, w], c: SIMD[.int32, w]) -> SIMD[
        .int32, w
    ]:
        return 3 * a - b + 2 * c


def _scalar(row: Tuple[Int32, Int32, Int32]) raises -> Int32:
    return row[0] * 3 - row[1] + row[2] * 2


def _case(n: Int, mode: Int) raises:
    comptime widths = [0, 1, 4, 8, 16, 32, 64]
    comptime variants = len(widths)
    var m = n if mode == 0 else (n // 3 if mode == 1 else n // 2)
    var k = n if mode == 0 else (0 if mode == 1 else n - 3)
    var start = n // 7 if mode == 2 else 0
    var cap = n // 2 + 1 if mode == 2 else n
    var a = List[Int32](length=n + 1, fill=Int32(0))
    var b = List[Int32](length=m + 3, fill=Int32(0))
    var c = List[Int32](length=k + 5, fill=Int32(0))
    for i in range(len(a)):
        a[i] = Int32(19 * i)
    for i in range(len(b)):
        b[i] = Int32(7 * i)
    for i in range(len(c)):
        c[i] = Int32(5 * i)
    var rows = padded_zip_three(
        ImmSpan(a)[1:],
        ImmSpan(b)[3:],
        ImmSpan(c)[5:],
        fills=(Int32(13), Int32(97), Int32(8)),
    )
    var buf = List[Int32](length=cap + 2, fill=Int32(-1))
    var expected = buf.copy()
    for i in range(cap):
        var j = start + i
        var y = b[j + 3] if j < m else Int32(97)
        var z = c[j + 5] if j < k else Int32(8)
        expected[i + 1] = 3 * a[j + 1] - y + 2 * z
    var reps = max(2, 8192 // n)
    for sample in range(-2, 7):
        for turn in range(variants):
            comptime for p in range(variants):
                if (turn + sample + 2) % variants == p:
                    comptime w = widths[p]

                    def run() raises {rows, mut buf, start, cap} -> UInt64:
                        keep(rows)
                        var out = MutSpan(buf)[1 : 1 + cap]
                        var count: Int
                        comptime if w == 0:
                            count = project_rows_into(
                                rows, out, _scalar, start=start
                            )
                        else:
                            count = project_three_into[w](
                                rows, out, _Mix(), start=start
                            )
                        keep(buf)
                        return (
                            UInt64(count)
                            + UInt64(buf[1])
                            + UInt64(buf[1 + cap // 2])
                            + UInt64(buf[cap])
                        )

                    measure(mode, n, w, sample, run, repetitions=reps)
                    if sample == -2:
                        assert_equal(buf, expected)


def main() raises:
    header()
    for n in [7, 65, 4099, 65539, 1048583]:
        for mode in range(3):
            _case(n, mode)
