"""One, paired and independent Student tests."""

from std.benchmark import black_box
from datastructures import (
    StatisticsError,
    one_sample_t_test,
    paired_t_test,
    two_sample_t_test,
    PooledVariance,
)
from inference_inputs import observations, parameters
from inference_timing import header, measure


def run(n: Int, index: Int) raises:
    var a = observations(n, index, False)
    var b = observations(n, index, True)
    var mu = parameters(index)[2]
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def one() raises StatisticsError {
                        a, mu
                    } -> Tuple[Float64, Float64]:
                        var r = one_sample_t_test[w](black_box(a), mu)
                        return r.statistic, r.p_value

                    def paired() raises StatisticsError {
                        a, b
                    } -> Tuple[Float64, Float64]:
                        var r = paired_t_test[w](black_box(a), black_box(b))
                        return r.statistic, r.p_value

                    def welch() raises StatisticsError {
                        a, b
                    } -> Tuple[Float64, Float64]:
                        var r = two_sample_t_test[w](black_box(a), black_box(b))
                        return r.statistic, r.p_value

                    def pooled() raises StatisticsError {
                        a, b
                    } -> Tuple[Float64, Float64]:
                        var r = two_sample_t_test[w](
                            black_box(a), black_box(b), PooledVariance()
                        )
                        return r.statistic, r.p_value

                    measure(n, index, 0, w, sample, one)
                    measure(n, index, 1, w, sample, paired)
                    measure(n, index, 2, w, sample, welch)
                    measure(n, index, 3, w, sample, pooled)


def main() raises:
    header()
    for n in [7, 67, 1027, 16387]:
        for index in [1, 14]:
            run(n, index)
