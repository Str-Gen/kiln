"""Time complete zeta batches on the comparison inputs."""

from std.benchmark import black_box
from datastructures import SpecialFunctionError, riemann_zeta_many
from transcendental_inputs import zeta_point
from gamma_timing import header, measure, points


def run(n: Int, index: Int) raises:
    var a = List[Float64](capacity=n)

    for i in range(n):
        a.append(zeta_point(i % 1027, index))

    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def evaluate() raises SpecialFunctionError {a} -> Float64:
                        return points(riemann_zeta_many[w](black_box(a)))

                    measure(n, index, 0, w, sample, evaluate)


def main() raises:
    header()
    for n in [7, 67, 1027]:
        for index in [0, 1, 2, 3, 4, 5, 6]:
            run(n, index)
