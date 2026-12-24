"""Normality sums against sorted probabilities and analytic tails."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import abs, inf, isfinite, log, nan, sqrt
from datastructures import NormalDistribution, anderson_darling_normal


def _near(x: Float64, y: Float64, tol: Float64 = 3e-12) raises:
    assert_true(isfinite(x))
    assert_true(abs(x - y) <= tol * (1 + abs(y)), String(x, " vs ", y))


def _reference(
    v: ImmSpan[Float64, _], dist: NormalDistribution
) raises -> Float64:
    var a = List[Float64]()
    for x in v:
        a.append(x)
    sort(a)
    var n = len(a)
    var total = Float64(0)
    for i in range(n):
        var (p, _) = dist.tails(a[i])
        var (_, q) = dist.tails(a[n - 1 - i])
        total += Float64(2 * i + 1) * (log(p) + log(q))
    return -Float64(n) - total / Float64(n)


def test_reference_and_sorted() raises:
    var data: List[Float64] = [1]
    var known = NormalDistribution(1.25, 2.5)
    var sum = Float64(0)
    var squares = Float64(0)
    for i in range(73):
        var v = Float64((17 * i + i * i) % 23 - 11) / 4
        data.append(v)
        sum += v
        squares += v * v
        if not i:
            continue
        var n = Float64(i + 1)
        var est = NormalDistribution(
            sum / n, sqrt((squares - sum * sum / n) / (n - 1))
        )
        var want = _reference(data[1:], est)
        var fixed = _reference(data[1:], known)
        var original = data.copy()
        comptime for w in [1, 2, 4, 8]:
            _near(anderson_darling_normal[w](data[1:]), want)
            _near(anderson_darling_normal[w](data[1:], known), fixed)
        assert_equal(data, original)
        var a = data.copy()
        _ = a.pop(0)
        sort(a)
        _near(anderson_darling_normal[4](a), want)


def test_two_and_constant() raises:
    var v: List[Float64] = [2, 5]
    _near(anderson_darling_normal(v), 0.2504824087501869)
    var a = List[Float64](length=39, fill=4)
    _near(
        anderson_darling_normal[8](a, NormalDistribution(4, 1)),
        39 * (2 * log(Float64(2)) - 1),
    )
    with assert_raises():
        _ = anderson_darling_normal(a)
    with assert_raises():
        _ = anderson_darling_normal(a[:1])
    with assert_raises():
        _ = anderson_darling_normal(a[:0], NormalDistribution())


def test_large_log_survival() raises:
    var z: List[Float64] = [8, 10, 38, 40, 100, 1024]
    # One observation against N(0,1), using the Mills expansion.
    var expected: List[Float64] = [
        34.01343715991457,
        52.23128515051247,
        725.5572160188201,
        803.6084420137538,
        5004.524208694205,
        524294.8504112925,
    ]
    var normal = NormalDistribution()
    for i in range(len(z)):
        var a: List[Float64] = [z[i]]
        _near(anderson_darling_normal(a, normal), expected[i], 2e-14)
        a[0] = -z[i]
        _near(anderson_darling_normal(a, normal), expected[i], 2e-14)
        var batch = List[Float64](length=17, fill=z[i])
        comptime for w in [1, 2, 4, 8]:
            _near(
                anderson_darling_normal[w](batch, normal),
                17 * expected[i],
                1e-13,
            )


def test_weight_before_square() raises:
    var data = List[Float64](length=104, fill=0)
    data[103] = 1e155
    var expected = (Float64(1e155) / 208) * Float64(1e155)
    comptime for w in [1, 2, 4, 8]:
        _near(
            anderson_darling_normal[w](data, NormalDistribution()),
            expected,
            1e-14,
        )


def test_affine_invariance_and_range() raises:
    var sample: List[Float64] = [-5, 0, 2, 1, -1, 0, 3]
    var shifted = List[Float64]()
    var tiny = List[Float64]()
    for v in sample:
        shifted.append(Float64(1 << 50) + v)
        tiny.append(Float64(5e-324) * v)
    var want = anderson_darling_normal(sample)
    _near(anderson_darling_normal[8](shifted), want)
    _near(anderson_darling_normal[4](tiny), want)
    var hi = Float64.max_finite
    var extremes: List[Float64] = [-hi, hi]
    _near(anderson_darling_normal(extremes), 0.2504824087501869)
    var a: List[Float64] = [hi]
    var b: List[Float64] = [2]
    _near(
        anderson_darling_normal(a, NormalDistribution(-hi, hi)),
        anderson_darling_normal(b, NormalDistribution()),
    )
    with assert_raises():
        _ = anderson_darling_normal(a, NormalDistribution())
    for bad in [nan[.float64](), inf[.float64]()]:
        extremes[0] = bad
        with assert_raises():
            _ = anderson_darling_normal(extremes)
        with assert_raises():
            _ = anderson_darling_normal(extremes, NormalDistribution())


def test_long_runs_and_distinct_neighbors() raises:
    var normal = NormalDistribution(1.25, 2.5)
    var data = List[Float64]()
    for k in range(-9, 10):
        var copies = 1 + (k + 9) * (k + 9) % 113
        for _ in range(copies):
            data.append(Float64(k) / 4)
    for n in [95, 103, 127, 129, len(data) - 1, len(data)]:
        var want = _reference(data[:n], normal)
        comptime for w in [1, 2, 4, 8]:
            _near(anderson_darling_normal[w](data[:n], normal), want)
    for i in range(len(data)):
        data[i] += Float64(i) / 1048576
    var distinct = _reference(data, normal)
    comptime for w in [1, 2, 4, 8]:
        _near(anderson_darling_normal[w](data, normal), distinct)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
