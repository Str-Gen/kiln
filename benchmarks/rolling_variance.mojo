"""Eight independent streams, including setup and all defined sample variance queries."""

from std.benchmark import black_box, keep
from datastructures import RollingVariance
from summary_inputs import columns
from summary_timing import measure, score
from timing import header


def _run[width: Int](n: Int, mode: Int, capacity: Int) raises:
    var data = columns[width](n, Int(mode == 3))
    var values = Span(data)

    def one() raises {values, n, capacity} -> Float64:
        var series = black_box(values)
        var checksum = SIMD[.float64, width](0)
        for group in range(8 // width):
            var s = RollingVariance[width](capacity)
            for i in range(n):
                s.push(series[group * n + i])
                if i >= 1:
                    checksum += score(s.sample_variance())
            keep(s)
        return checksum.reduce_add()

    measure(n, mode, width, max(1, 1024 // n), one)


def main() raises:
    header()
    var params: List[Int] = [2, 17, 257, 17]
    for n in [7, 257, 4099, 65539]:
        for mode in range(4):
            comptime for width in [1, 2, 4, 8]:
                _run[width](n, mode, params[mode])
