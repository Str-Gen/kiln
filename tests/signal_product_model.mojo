"""Small direct cyclic and lag sums, independent of Fourier conventions."""

from std.collections import ImmSpan
from std.math import abs
from std.testing import assert_equal, assert_true


def samples(n: Int, k: Int) -> List[Float64]:
    var x = List[Float64]()
    for i in range(n):
        x.append(Float64((k * i + i * i + 9) % 29 - 14) / 8)
    return x^


def check(got: ImmSpan[Float64, _], want: ImmSpan[Float64, _]) raises:
    assert_equal(len(got), len(want))
    for j in range(len(got)):
        assert_true(
            abs(got[j] - want[j]) <= 1e-10 * max(Float64(1), abs(want[j]))
        )


def cyclic[
    correlate: Bool
](a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) -> List[Float64]:
    var n = len(a)
    var y = List[Float64](length=n, fill=0)
    for lag in range(n):
        for j in range(n):
            var k = lag + j if correlate else lag - j
            y[lag] += a[j] * b[(n + k) % n]
    return y^
