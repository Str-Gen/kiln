"""Bracket a root with a compile-time choice of interpolation width."""

from datastructures import RootStatus, toms748_solve


def main() raises:
    var root = toms748_solve[4](lambda (x: Float64): x * x - 2, 0, 2)
    if root.status == RootStatus.converged:
        print(root.estimate(), root.evaluations)
    else:
        print(root.status, root.lower, root.upper)
