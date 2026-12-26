"""Bernstein polynomials, endpoint tangents, affine changes and batched curves."""
from std.collections import Array
from std.math import inf, nan, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import BezierCurve, CurvePoints, InterpolationError


comptime P = Array[Float64, 2]


@fieldwise_init
struct Plan(CurvePoints):
    comptime dimension = 2
    var count: Int

    def __len__(self) -> Int:
        return self.count

    def point(self, i: Int) -> P:
        return [Float64(i * i % 17) - 5, Float64(i % 7) - 4]


def close(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 2e-12 * max(Float64(1), abs(y)))


def _model(plan: Plan, t: Float64, prime: Bool) -> P:
    var degree = len(plan) - 1 - Int(prime)
    var choose = Float64(1)
    var result = P(fill=0)
    for i in range(degree + 1):
        var w = choose
        for _ in range(i):
            w *= t
        for _ in range(degree - i):
            w *= 1 - t
        for k in range(2):
            var a = plan.point(i)[k]
            if prime:
                a = (plan.point(i + 1)[k] - a) * Float64(degree + 1)
            result[k] += a * w
        choose *= Float64(degree - i) / Float64(i + 1)
    return result^


def test_against_bernstein() raises:
    for count in [2, 3, 4, 5, 6, 9, 17, 33]:
        var plan = Plan(count)
        var curve = BezierCurve[2](plan)
        assert_equal(len(curve), count)
        for i in range(65):
            var t = Float64(i) / 64
            var point = curve.value(t)
            var dp = curve.tangent(t)
            var expected = _model(plan, t, False)
            var tangent = _model(plan, t, True)
            for k in range(2):
                close(point[k], expected[k])
                close(dp[k], tangent[k])


def test_affine_reversal_and_ownership() raises:
    var p = Plan(7)
    var data = List[P]()
    for i in range(7):
        var a = p.point(6 - i)
        data.append([3 * a[1] - 2 * a[0] + 4, -a[0] - 1])
    var transformed = BezierCurve[2](data)
    data.clear()
    var c = BezierCurve[2](p)
    for j in range(33):
        var t = Float64(j) / 32
        var q = c.value(t)
        var v = c.tangent(t)
        var a = transformed.value(1 - t)
        var b = transformed.tangent(1 - t)
        close(a[0], 3 * q[1] - 2 * q[0] + 4)
        close(a[1], -q[0] - 1)
        close(b[0], 2 * v[0] - 3 * v[1])
        close(b[1], v[0])


def test_odd_batches_match_scalar() raises:
    var times: List[Float64] = [-1.0]
    for i in range(133):
        times.append(Float64((17 * i) % 59) / 58)
    for count in [2, 3, 4, 8, 19]:
        var curve = BezierCurve[2](Plan(count))
        for n in [0, 1, 2, 3, 4, 7, 8, 9, 17, 133]:
            var q = Span(times)[1 : 1 + n]
            comptime for w in [1, 2, 4, 8]:
                var points = curve.values[w](q)
                var tangents = curve.tangents[w](q)
                assert_equal(len(points), n)
                assert_equal(len(tangents), n)
                for i in range(n):
                    var x = curve.value(q[i])
                    var v = curve.tangent(q[i])
                    for j in range(2):
                        assert_equal(points[i][j], x[j])
                        assert_equal(tangents[i][j], v[j])


def test_exact_endpoints_and_tangent() raises:
    comptime V = Array[Float64, 3]
    var a: V = [-0.0, 3, -7]
    var b: V = [2, 1, -1]
    var c: V = [4, -2, 7]
    var data: List[V] = [a.copy(), b.copy(), c.copy()]
    var curve = BezierCurve[3](data)
    var first = curve.value(0.0)
    var last = curve.value(1.0)
    var start = curve.tangent(0.0)
    var end = curve.tangent(1.0)
    for k in range(3):
        assert_equal(bitcast[.uint64](first[k]), bitcast[.uint64](a[k]))
        assert_equal(bitcast[.uint64](last[k]), bitcast[.uint64](c[k]))
        assert_equal(start[k], 2 * (b[k] - a[k]))
        assert_equal(end[k], 2 * (c[k] - b[k]))


def test_extreme_control_polygon() raises:
    var m = Float64(1.6e308)
    var data: List[P] = [[m, m], [-m, m], [m, m]]
    var arc = BezierCurve[2](data)
    assert_equal(arc.value(0.5)[0], 0.0)
    assert_equal(arc.value(0.5)[1], m)
    assert_equal(arc.tangent(0.5)[0], 0.0)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = arc.tangent(0.0)
    var t: List[Float64] = [0.5, 0.5, 0.5, 1.0]
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = arc.tangents[4](t)
    var p: List[P] = [[1e-310, 0], [3e-310, 1]]
    var line = BezierCurve[2](p)
    assert_true(line.value(0.25)[0] > 1e-310)
    assert_equal(line.tangent(1.0)[0], p[1][0] - p[0][0])


def test_empty_domain_and_nonfinite() raises:
    for n in [0, 1]:
        with assert_raises(error=InterpolationError.invalid_shape):
            _ = BezierCurve[2](Plan(n))
    var q = BezierCurve[2](Plan(4))
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = q.value(-1e-24)
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = q.tangent(1.1)
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        var p: List[P] = [[0, 0], [0, x]]
        with assert_raises(error=InterpolationError.nonfinite_data):
            _ = BezierCurve[2](p)
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = q.tangent(x)
        var queries: List[Float64] = [0.0, 0.5, 1.0, x]
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = q.values[4](queries)
    var bad: List[Float64] = [0.0, 1.5, nan[.float64]()]
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = q.tangents[8](bad)


def test_high_degree_affine_and_alternating() raises:
    for n in [5, 17, 129, 513, 1025, 4097]:
        var data = List[P]()
        for i in range(n):
            data.append([Float64(i), Float64(1) if i % 2 == 0 else Float64(-1)])
        var curve = BezierCurve[2](data)
        var t: List[Float64] = [
            0.0,
            1e-18,
            0.125,
            0.25,
            0.499,
            0.5,
            0.75,
            0.9,
            1.0,
        ]
        var values = curve.values[4](t)
        var tangents = curve.tangents[4](t)
        for j in range(len(t)):
            var degree = Float64(n - 1)
            var u = 1 - 2 * t[j]
            var alt = Float64(1)
            for _ in range(n - 2):
                alt *= u
            close(values[j][0], degree * t[j])
            close(tangents[j][0], degree)
            close(values[j][1], alt * u)
            close(tangents[j][1], -2 * degree * alt)


def test_tiny_parameter_huge_inner_control() raises:
    var data: List[P] = [[0, 0], [0, 0], [1e300, -1e300], [0, 0], [0, 0]]
    var c = BezierCurve[2](data)
    close(c.value(1e-200)[0] / 1e-100, 6)
    close(c.tangent(1e-200)[1] / 1e100, -12)


def test_very_small_basis_times_large_control() raises:
    # Each endpoint has basis weight 2^-1200 at half. The weighted
    # value and its derivative remain normal binary64 numbers.
    var p = List[P]()
    for _ in range(1201):
        p.append([0.0, 0.0])
    p[0][0] = ldexp(Float64(1), Int32(1000))
    p[1200][1] = p[0][0]
    var curve = BezierCurve[2](p)
    var y = curve.value(0.5)
    var v = curve.tangent(0.5)
    var unit = ldexp(Float64(1), Int32(-200))
    close(y[0] / unit, 1.0)
    close(y[1] / unit, 1.0)
    close(v[0] / unit, -2400)
    close(v[1] / unit, 2400)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
