"""Shared positive inputs and scale-aware checks."""

from std.math import abs, isfinite
from std.testing import assert_true


def close(got: Float64, want: Float64, eps: Float64 = 3e-14) raises:
    assert_true(
        isfinite(got) and got > 0 and abs(got - want) <= eps * want + 1e-323,
        String("got ", got, " expected ", want),
    )


def samples(n: Int) -> List[Float64]:
    var a = List[Float64]()
    for i in range(n):
        a.append(Float64(1 + (113 * i + 27) % 997) / 16)
    return a^
