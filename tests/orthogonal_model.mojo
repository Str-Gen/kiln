"""Small-degree independent expansions and comparison helpers."""
from std.math import abs, isfinite
from std.testing import assert_true


def factorial(n: Int) -> Float64:
    var value = Float64(1)
    for k in range(2, n + 1):
        value *= Float64(k)
    return value


def power(x: Float64, n: Int) -> Float64:
    var value = Float64(1)
    for _ in range(n):
        value *= x
    return value


def near(
    value: Float64, expected: Float64, tol: Float64 = 2e-13, scale: Float64 = 1
) raises:
    assert_true(
        isfinite(value)
        and abs(value - expected)
        <= tol * max(abs(expected), scale) + Float64(1e-323),
        String(value, " vs ", expected),
    )
