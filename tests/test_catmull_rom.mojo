"""Centripetal knots, nonuniform interpolation pyramids and seam tangents."""
from std.collections import Array
from std.math import inf, nan, sqrt
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import CatmullRom, CurvePoints, InterpolationError


comptime P = Array[Float64, 2]


struct Route(CurvePoints):
    def __init__(out self):
        pass

    comptime dimension = 2

    def __len__(self) -> Int:
        return 7

    def point(self, i: Int) -> P:
        return [Float64(i * i), Float64((17 * i + 2) % 13)]


def _step(a: P, b: P) -> Float64:
    var dx = a[0] - b[0]
    var dy = a[1] - b[1]
    return sqrt(sqrt(dx * dx + dy * dy))


def _pyramid(
    route: Route, i: Int, u: Float64, k: Int
) -> Tuple[Float64, Float64]:
    # Barry–Goldman interpolation with the derivative propagated
    # through affine blends, independent of stored knot slopes.
    var pos = Array[Float64, 4](fill=0)
    var dx = Array[Float64, 4](fill=0)
    var t = Array[Float64, 4](fill=0)
    for j in range(4):
        var index = (i + j + len(route) - 1) % len(route)
        pos[j] = route.point(index)[k]
        if j:
            t[j] = t[j - 1] + _step(
                route.point((index + len(route) - 1) % len(route)),
                route.point(index),
            )
    var s = t[1] + u * (t[2] - t[1])
    for degree in range(1, 4):
        for j in range(4 - degree):
            var a = t[j] if degree < 3 else t[1]
            var b = t[j + degree] if degree < 3 else t[2]
            dx[j] = (
                (b - s) * dx[j] + (s - a) * dx[j + 1] + pos[j + 1] - pos[j]
            ) / (b - a)
            pos[j] = ((b - s) * pos[j] + (s - a) * pos[j + 1]) / (b - a)
    return (pos[0], dx[0])


def close(x: Float64, y: Float64) raises:
    assert_true(abs(x - y) <= 2e-12 * max(Float64(1), abs(y)))


def test_pyramid_and_knots() raises:
    var route = Route()
    for loop in [False, True]:
        var path = CatmullRom[2](route, closed=loop)
        assert_equal(len(path), len(route))
        var knots = Float64(0)
        for i in range(len(route) - 1 + Int(loop)):
            close(path.parameter(i), knots)
            var p = route.point(i)
            var q = route.point((i + 1) % len(route))
            var a = path.parameter(i)
            var b = (
                path.parameter(i + 1) if i + 1
                < len(route) else path.max_parameter()
            )
            knots += _step(p, q)
            close(b, knots)
            for k in range(2):
                assert_equal(path.value(a)[k], p[k])
                assert_equal(path.value(b)[k], q[k])
                for j in range(17):
                    var u = Float64(j) / 16
                    var s = a + u * (b - a)
                    var expected = _pyramid(route, i, u, k)
                    close(path.value(s)[k], expected[0])
                    close(path.tangent(s)[k], expected[1])
        close(path.max_parameter(), knots)
        if loop:
            for k in range(2):
                assert_equal(
                    path.value(0.0)[k], path.value(path.max_parameter())[k]
                )
                assert_equal(
                    path.tangent(0.0)[k], path.tangent(path.max_parameter())[k]
                )


def test_batch_tails_shifted_and_scalar() raises:
    var route = Route()
    var path = CatmullRom[2](route, closed=True)
    var times: List[Float64] = [-1.0]
    for i in range(121):
        times.append(Float64((17 * i) % 59) / 58 * path.max_parameter())
    for i in range(len(route)):
        times.append(path.parameter(i))
    times.append(path.max_parameter())
    for n in [0, 1, 3, 7, 8, 9, 16, 19, 129]:
        var params = Span(times)[1 : 1 + n]
        comptime for w in [1, 2, 4, 8]:
            var values = path.values[w](params)
            var tangents = path.tangents[w](params)
            assert_equal(len(values), n)
            assert_equal(len(tangents), n)
            for i in range(n):
                for k in range(2):
                    close(values[i][k], path.value(params[i])[k])
                    close(tangents[i][k], path.tangent(params[i])[k])


def test_scaled_translation_and_ownership() raises:
    var route = Route()
    var data = List[P]()
    for i in range(len(route)):
        var p = route.point(i)
        data.append([4 * p[0] + 7, -4 * p[1] - 1])
    var q = CatmullRom[2](data)
    data.clear()
    var path = CatmullRom[2](route)
    var duplicate = q.copy()
    close(q.max_parameter(), 2 * path.max_parameter())
    for i in range(65):
        var t = Float64(i) / 64 * path.max_parameter()
        var a = path.value(t)
        var b = duplicate.value(2 * t)
        var c = path.tangent(t)
        var d = duplicate.tangent(2 * t)
        close(b[0], 4 * a[0] + 7)
        close(b[1], -4 * a[1] - 1)
        close(d[0], 2 * c[0])
        close(d[1], -2 * c[1])


def test_open_and_closed_three_dimensions() raises:
    comptime V = Array[Float64, 3]
    var data: List[V] = [[0, 0, 1], [4, 0, 1], [4, 1, 1], [0, 1, 1]]
    var q = CatmullRom[3](data)
    assert_equal(q.max_parameter(), 5.0)
    assert_equal(q.parameter(0), 0.0)
    assert_equal(q.parameter(1), 2.0)
    assert_equal(q.parameter(2), 3.0)
    assert_equal(q.parameter(3), 5.0)
    var loop = CatmullRom[3](data, closed=True)
    assert_equal(loop.max_parameter(), 6.0)
    for i in range(81):
        var x = Float64(i) / 16
        for k in range(3):
            assert_equal(q.value(x)[k], loop.value(x)[k])
            assert_equal(q.tangent(x)[k], loop.tangent(x)[k])
        assert_equal(q.value(x)[2], 1.0)
        assert_equal(q.tangent(x)[2], 0.0)


def test_extreme_distances() raises:
    for s in [Float64(1e-200), Float64(1e200), Float64(1.0e308)]:
        var data: List[P] = [[-s, -s], [s, -s], [s, s], [-s, s]]
        var path = CatmullRom[2](data, closed=True)
        var delta = path.parameter(1)
        close(delta / sqrt(s), sqrt(Float64(2)))
        assert_equal(path.value(delta)[0], s)
        assert_equal(path.value(delta)[1], -s)
        var mid = path.value(delta / 2)
        close(mid[0] / s, 0.0)
        assert_true(mid[1] < -s)


def test_invalid_paths_and_queries() raises:
    var data = List[P]()
    for i in range(4):
        with assert_raises(error=InterpolationError.invalid_shape):
            _ = CatmullRom[2](data)
        data.append([Float64(i), 0])
    var p = CatmullRom[2](data)
    for j in [-1, 4]:
        with assert_raises(error=InterpolationError.out_of_domain):
            _ = p.parameter(j)
    data[3] = data[0].copy()
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = CatmullRom[2](data)
    data[3] = data[2].copy()
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = CatmullRom[2](data, closed=True)
    data[3][0] = nan[.float64]()
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = CatmullRom[2](data)
    with assert_raises(error=InterpolationError.nonfinite_argument):
        _ = p.tangent(inf[.float64]())
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = p.value(-1e-16)
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = p.tangent(p.max_parameter() + 1)
    var q: List[Float64] = [0.0, 1.0, 2.0, nan[.float64]()]
    with assert_raises(error=InterpolationError.nonfinite_argument):
        _ = p.values[4](q)


def test_unit_square_exact_midpoint() raises:
    # First segment has x(t)=t/2 + 3t²/2 - t³ and y(t)=(t²-t)/2.
    var p: List[P] = [[0, 0], [1, 0], [1, 1], [0, 1]]
    for closed in [False, True]:
        var path = CatmullRom[2](p, closed=closed)
        for i in range(17):
            var t = Float64(i) / 16
            var point = path.value(t)
            var dp = path.tangent(t)
            assert_equal(point[0], t / 2 + 1.5 * t * t - t * t * t)
            assert_equal(point[1], (t * t - t) / 2)
            assert_equal(dp[0], 0.5 + 3 * t * (1 - t))
            assert_equal(dp[1], t - 0.5)


def test_complete_and_partial_groups_at_knots() raises:
    var p: List[P] = [[-0.0, 0], [1, 1], [1, -2], [2, 2], [4, 1]]
    for closed in [False, True]:
        var path = CatmullRom[2](p, closed=closed)
        var times = List[Float64]()
        for j in range(19):
            if j == 13:
                times.append(path.parameter(1) * 0.25)
            elif j % 5 == 1:
                times.append(path.max_parameter())
            else:
                times.append(path.parameter((3 * j) % 5))
        comptime for w in [1, 2, 4, 8]:
            var y = path.values[w](times)
            var d = path.tangents[w](times)
            for i in range(len(times)):
                var a = path.value(times[i])
                var b = path.tangent(times[i])
                for k in range(2):
                    assert_equal(y[i][k], a[k])
                    assert_equal(d[i][k], b[k])
                    if i != 13 and i % 5 != 1:
                        assert_equal(a[k], p[(3 * i) % 5][k])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
