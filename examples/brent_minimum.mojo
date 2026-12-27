from datastructures import brent_minimum


def main() raises:
    var r = brent_minimum(
        lambda (x: Float64) -> Float64: (x - 2) * (x - 2) + 1, -3, 6
    )
    print(r.x, r.score, r.evaluations, r.converged)
