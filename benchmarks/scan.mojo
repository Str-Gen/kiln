"""Ordered integer prefix sums including ownership cost, on a subspan."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.sys import simd_width_of
from std.testing import assert_equal
from datastructures import IntSum, exclusive_scan, inclusive_scan
from datastructures.scan import _Integers, _prefix_blocks
from timing import header, measure


@inline(.never)
def _run[inclusive: Bool, width: Int](values: ImmSpan[Int, _]) -> List[Int]:
    comptime if width == 0:
        # Same stores as the vector kernel without any lane grouping.
        return _prefix_blocks[IntSum, inclusive, 1](
            _Integers[values.origin](values), len(values), 9
        )
    elif inclusive:
        return inclusive_scan[IntSum, width](values, 9)
    else:
        return exclusive_scan[IntSum, width](values, 9)


def _bench[
    inclusive: Bool, width: Int
](values: ImmSpan[Int, _], name: StringSpan) raises:
    var n = len(values)
    assert_equal(_run[inclusive, width](values), _run[inclusive, 1](values))

    def run(i: Int) {values, n} -> Int:
        var result = _run[inclusive, width](black_box(values))
        keep(result)
        return result[i % n] if n else 0

    measure(
        "inclusive" if inclusive else "exclusive",
        n,
        name,
        max(2, min(50000, 1048576 // max(1, n))),
        run,
    )


def main() raises:
    header()
    for n in [0, 3, 8, 17, 257, 65539, 8388611]:
        var data = List[Int](capacity=n + 1)
        var state = UInt64(20261221)
        for _ in range(n + 1):
            state = state * 6364136223846793005 + 1442695040888963407
            data.append(Int(state >> 56) - 128)
        var values = Span(data)[1:]
        comptime for inclusive in [True, False]:
            _bench[inclusive, 1](values, "ordered")
            _bench[inclusive, 0](values, "scalar")
            _bench[inclusive, 2](values, "w2")
            _bench[inclusive, 4](values, "w4")
            _bench[inclusive, simd_width_of[Int]()](values, "native")
