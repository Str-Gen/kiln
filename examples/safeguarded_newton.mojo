"""Choose which derivative samples a bracketed solve will use."""

from datastructures import HalleyStep, safeguarded_newton, safeguarded_root


def main() raises:
    var root = safeguarded_newton(lambda (x: Float64): (x * x - 2, 2 * x), 0, 2)
    print(root.estimate(), root.status, root.evaluations)
    var other = safeguarded_root[HalleyStep](
        lambda (x: Float64): (x * x - 2, 2 * x, Float64(2)), 0, 2
    )
    print(other.estimate(), other.status, other.evaluations)
