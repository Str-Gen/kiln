"""Independent checks for the defining integrals on strictly positive inputs."""

from std.math import isfinite, sqrt
from std.testing import assert_true


def near(value: Float64, expected: Float64, scale: Float64 = 0) raises:
    var bound = Float64(2e-13) * (abs(expected) + scale) + Float64(2e-323)
    assert_true(
        isfinite(value)
        and isfinite(expected)
        and abs(value - expected) <= bound,
        String(t"{value} vs {expected} ± {bound}"),
    )


def integral(x: Float64, y: Float64, z: Float64, p: Float64 = 0) -> Float64:
    # t = u^-2 - 1 maps the half-line to [0, 1] without a tail cutoff.
    comptime n = 8192
    var total = Float64(0)
    var error = Float64(0)
    for i in range(n + 1):
        var u = Float64(i) / n
        var v = u * u
        var root = sqrt(
            (1 + (x - 1) * v) * (1 + (y - 1) * v) * (1 + (z - 1) * v)
        )
        var value = Float64(1) / root
        if p > 0:
            value *= 3 * v / (1 + (p - 1) * v)
        var weight = Float64(1 if i == 0 or i == n else 2 if i % 2 == 0 else 4)
        var term = weight * value - error
        var next_total = total + term
        error = (next_total - total) - term
        total = next_total
    return total / (3 * n)
