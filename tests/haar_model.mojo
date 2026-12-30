"""Explicit scalar inner products and deterministic signal samples."""

from std.collections import ImmSpan
from std.math import abs, sqrt
from std.testing import assert_equal, assert_true


def signal(n: Int) -> List[Float64]:
    var a = List[Float64]()
    for i in range(n):
        a.append(Float64((i * 71 + i * i * 13 + 23) % 251 - 125) / 8)
    return a^


def analysis(x: ImmSpan[Float64, _]) -> List[Float64]:
    var a = List[Float64]()
    for j in range(0, len(x) - 1, 2):
        a.append(x[j] / sqrt(Float64(2)) + x[j + 1] / sqrt(Float64(2)))
    if len(x) % 2:
        a.append(x[len(x) - 1])
    for j in range(0, len(x) - 1, 2):
        a.append(x[j] / sqrt(Float64(2)) - x[j + 1] / sqrt(Float64(2)))
    return a^


def near(
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], eps: Float64 = 5e-14
) raises:
    assert_equal(len(a), len(b))
    for j in range(len(a)):
        assert_true(
            abs(a[j] - b[j]) <= eps,
            String("at ", j, " got ", a[j], " expected ", b[j]),
        )


def energy(x: ImmSpan[Float64, _]) -> Float64:
    var s = Float64(0)
    for v in x:
        s += v * v
    return s


def synthesis(x: ImmSpan[Float64, _]) -> List[Float64]:
    var n = len(x)
    var a = List[Float64]()
    var split = n - n // 2
    for j in range(n // 2):
        a.append(x[j] / sqrt(Float64(2)) + x[split + j] / sqrt(Float64(2)))
        a.append(x[j] / sqrt(Float64(2)) - x[split + j] / sqrt(Float64(2)))
    if n % 2:
        a.append(x[split - 1])
    return a^
