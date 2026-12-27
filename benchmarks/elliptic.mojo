"""Complete and incomplete Legendre integrals and Jacobi function triples."""

from std.benchmark import black_box, keep
from datastructures import JacobiElliptic, SpecialFunctionError
from elliptic_inputs import EllipticInputs
from gamma_timing import header, measure, points


def _score(xs: List[JacobiElliptic]) -> Float64:
    keep(xs)
    var total = Float64(0)
    for i in [0, len(xs) // 2, len(xs) - 1]:
        for x in [xs[i].sn, xs[i].cn, xs[i].dn]:
            total += abs(x) + 0.25 * x
    return total


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for g in [0, 1, 3, 6]:
            var inputs = EllipticInputs(n, g)
            for op in range(7):
                for sample in range(-2, 7):
                    for turn in range(4):
                        comptime for j in range(4):
                            if (turn + sample + 2) % 4 == j:
                                comptime width = 1 << j

                                def run() raises SpecialFunctionError {
                                    inputs, op
                                } -> Float64:
                                    if op == 6:
                                        return _score(
                                            black_box(inputs).jacobi[width]()
                                        )
                                    return points(
                                        black_box(inputs).integral[width](op)
                                    )

                                measure(n, g, op, width, sample, run)
