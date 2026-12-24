"""One and two means with fixed population variances."""

from std.benchmark import black_box
from datastructures import StatisticsError, one_sample_z_test, two_sample_z_test
from inference_inputs import observations, parameters
from inference_timing import header, measure


def run(n: Int, index: Int) raises:
    var a = observations(n, index, False)
    var b = observations(n + index % 5, index, True)
    var (v, u, mu) = parameters(index)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def one() raises StatisticsError {
                        a, v, mu
                    } -> Tuple[Float64, Float64]:
                        var r = one_sample_z_test[w](black_box(a), v, mu)
                        return r.statistic, r.p_value

                    def independent() raises StatisticsError {
                        a, b, v, u
                    } -> Tuple[Float64, Float64]:
                        var r = two_sample_z_test[w](
                            black_box(a), black_box(b), v, u
                        )
                        return r.statistic, r.p_value

                    measure(n, index, 0, w, sample, one)
                    measure(n, index, 1, w, sample, independent)


def main() raises:
    header()
    for n in [7, 67, 1027, 16387]:
        for index in [1, 14]:
            run(n, index)
