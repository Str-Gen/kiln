"""Direct Simpson integration in the angle, independent of Carlson forms."""
from std.math import sin, sqrt, isfinite
from std.testing import assert_true


def near(value: Float64, expected: Float64, *, jacobi: Bool = False) raises:
    var allowed = Float64(1e-12) if jacobi else 8e-13 * abs(expected) + Float64(
        2e-323
    )
    assert_true(
        isfinite(value)
        and isfinite(expected)
        and abs(value - expected) <= allowed,
        String(t"{value} vs {expected} ± {allowed}"),
    )


def integrate(kind: Int, k: Float64, v: Float64, phi: Float64) -> Float64:
    comptime n = 8192
    var acc = Float64(0)
    var residual = Float64(0)
    for i in range(n + 1):
        var s = sin(phi * (Float64(i) / n))
        var d = sqrt((1 - k * s) * (1 + k * s))
        var f = d if kind == 2 else 1 / d
        if kind == 3:
            f /= 1 - v * s * s
        elif kind == 4:
            f *= s * s
        var coefficient = Float64(
            1 if i == 0 or i == n else 2 if i % 2 == 0 else 4
        )
        var a = f * coefficient - residual
        var total = acc + a
        residual = (total - acc) - a
        acc = total
    return (phi / (3 * n)) * acc
