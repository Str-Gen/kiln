"""Solve w exp(w) = x, selecting the real branch explicitly."""

from std.math import exp
from datastructures import (
    lambert_w0,
    lambert_wm1,
    lambert_w0_many,
    lambert_wm1_many,
)


def main() raises:
    for x in [-0.25, -0.125]:
        var u = lambert_w0(x)
        var v = lambert_wm1(x)
        print(x, u, v, u * exp(u), v * exp(v))
    var roots: List[Float64] = [-0.0625, -0.125, -0.25, -0.3, -0.35]
    print(lambert_w0_many[4](roots))
    print(lambert_wm1_many[4](roots))
