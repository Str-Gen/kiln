"""First lag, default lag and adjusted portmanteau tests."""

from std.benchmark import black_box
from datastructures import StatisticsError, ljung_box
from inference_inputs import observations
from inference_timing import header, measure


def run(n: Int, index: Int) raises:
    var a = observations(n, index, False)
    var k = min(n - 1, 31)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def first() raises StatisticsError {
                        a
                    } -> Tuple[Float64, Float64]:
                        var r = ljung_box[w](black_box(a), 1)
                        return r.statistic, r.p_value

                    def automatic() raises StatisticsError {
                        a
                    } -> Tuple[Float64, Float64]:
                        var r = ljung_box[w](black_box(a))
                        return r.statistic, r.p_value

                    def adjusted() raises StatisticsError {
                        a, k
                    } -> Tuple[Float64, Float64]:
                        var r = ljung_box[w](black_box(a), k, 2)
                        return r.statistic, r.p_value

                    measure(n, index, 0, w, sample, first)
                    measure(n, index, 1, w, sample, automatic)
                    measure(n, index, 2, w, sample, adjusted)


def main() raises:
    header()
    for n in [7, 67, 1027, 16387]:
        for index in [1, 14]:
            run(n, index)
