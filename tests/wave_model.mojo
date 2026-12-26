"""Bounds for oscillatory and exponentially varying wave families."""

from std.math import abs, isfinite
from std.testing import assert_true


def near(
    value: Float64, reference: Float64, scale: Float64 = 0, tol: Float64 = 2e-12
) raises:
    assert_true(isfinite(value) and isfinite(reference))
    var bound = tol * max(scale, abs(reference)) + Float64(4e-323)
    assert_true(
        abs(value - reference) <= bound,
        String(value, " vs ", reference, " within ", bound),
    )
