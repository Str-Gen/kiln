"""Independent polynomial and pointwise checks for interpolation."""

from std.math import inf, nan
from std.math.polynomial import polynomial_evaluate
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    BarycentricRational,
    UniformCubicSpline,
    CubicHermite,
    BilinearGrid,
    InterpolationError,
)


def _surface(x: Float64, y: Float64) -> Float64:
    return 3 - 4 * x + 5 * y - 2 * x * y


def test_bilinear_surface_and_corners() raises:
    for rows in range(2, 10):
        for cols in range(2, 13):
            var data = List[Float64]()
            for j in range(rows):
                for i in range(cols):
                    data.append(
                        _surface(Float64(i) / 2 - 3, 5 + Float64(j) * 2)
                    )
            var grid = BilinearGrid(data, rows, cols, dx=0.5, dy=2, x0=-3, y0=5)
            for j in range(4 * (rows - 1) + 1):
                var y = 5 + Float64(j) / 2
                for i in range(8 * (cols - 1) + 1):
                    var x = Float64(i) / 16 - 3
                    assert_equal(grid.value(x, y), _surface(x, y))


def test_bilinear_row_major_locality_and_ownership() raises:
    var state = UInt64(20261222)
    var data: List[Float64] = [-111]
    for _ in range(17 * 9):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(Float64(Int(state >> 48) - 32768))
    data.append(-222)
    var a = BilinearGrid(Span(data)[1:154], 9, 17)
    var b = a.copy()
    for j in range(8):
        for i in range(16):
            var k = 1 + 17 * j + i
            for u in range(9):
                for v in range(9):
                    var model = (
                        data[k] * Float64((8 - u) * (8 - v))
                        + data[k + 1] * Float64(u * (8 - v))
                        + data[k + 17] * Float64((8 - u) * v)
                        + data[k + 18] * Float64(u * v)
                    ) / 64
                    assert_equal(
                        a.value(
                            Float64(i) + Float64(u) / 8,
                            Float64(j) + Float64(v) / 8,
                        ),
                        model,
                    )
    var corner = data[153]
    data.clear()
    assert_equal(a.value(16, 8), corner)
    assert_equal(b.value(16, 8), corner)


def test_bilinear_extreme_and_rounded_cells() raises:
    var largest = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[.float64](UInt64(1))
    var values: List[Float64] = [-largest, largest, largest, largest]
    var g = BilinearGrid(values, 2, 2, dx=2 * tiny, dy=tiny)
    assert_equal(g.value(tiny, 0), 0)
    assert_equal(g.value(tiny, tiny), largest)
    assert_equal(g.value(2 * tiny, 0), largest)
    assert_equal(g.value(0, 0), -largest)
    var base = Float64(1e16)
    var x: List[Float64] = [0, 4, 6, 8, 12, 0, 4, 6, 8, 12]
    var offset = BilinearGrid(x, 2, 5, dx=3, x0=base)
    for i in range(0, 13, 2):
        assert_equal(offset.value(base + Float64(i), 0.25), Float64(i))
    var decimal = BilinearGrid(x, 2, 5, dx=0.1, x0=-0.3)
    for i in range(5):
        assert_equal(decimal.value(Float64(i).fma(0.1, -0.3), 1), x[i])


def test_bilinear_rejected_inputs() raises:
    var a: List[Float64] = [1, 2, 3, 4]
    var largest = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[.float64](UInt64(1))
    for n in [Int.min, -2, 0, 1, 3, Int.max]:
        with assert_raises(error=InterpolationError.invalid_shape):
            _ = BilinearGrid(a, n, 2)
        with assert_raises(error=InterpolationError.invalid_shape):
            _ = BilinearGrid(a, 2, n)
    for step in [0.0, -0.0, -1.0, inf[.float64](), nan[.float64]()]:
        with assert_raises(error=InterpolationError.invalid_axis):
            _ = BilinearGrid(a, 2, 2, dx=step)
        with assert_raises(error=InterpolationError.invalid_axis):
            _ = BilinearGrid(a, 2, 2, dy=step)
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = BilinearGrid(a, 2, 2, x0=largest)
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = BilinearGrid(a, 2, 2, y0=largest, dy=largest)
    var d = BilinearGrid(a, 2, 2)
    for x in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises(error=InterpolationError.invalid_axis):
            _ = BilinearGrid(a, 2, 2, x0=x)
        a[1] = x
        with assert_raises(error=InterpolationError.nonfinite_data):
            _ = BilinearGrid(a, 2, 2)
        assert_true(a[1] == x or x != x)
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = d.value(x, 0)
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = d.value(0, x)
    for x in [-tiny, Float64(1.0000000000000002)]:
        with assert_raises(error=InterpolationError.out_of_domain):
            _ = d.value(x, 0)
        with assert_raises(error=InterpolationError.out_of_domain):
            _ = d.value(0, x)
    assert_equal(d.value(1, 1), 4)


def _close(got: Float64, want: Float64, tolerance: Float64 = 2e-13) raises:
    assert_true(abs(got - want) <= tolerance * max(Float64(1), abs(want)))


def _cubic(x: Float64) -> Float64:
    return ((x - 3) * x + 2) * x - 5


def _slope(x: Float64) -> Float64:
    return (3 * x - 6) * x + 2


def test_hermite_cubic_on_nonuniform_knots() raises:
    var knots: List[Float64] = [-5, -2.5, -1, 0, 0.125, 0.25, 2, 5.25]
    var values = List[Float64]()
    var slopes = List[Float64]()
    for x in knots:
        values.append(_cubic(x))
        slopes.append(_slope(x))
    var f = CubicHermite(knots, values, slopes)
    for i in range(-640, 673):
        var x = Float64(i) / 128
        _close(f.value(x), _cubic(x))
        _close(f.derivative(x), _slope(x))
    for i in range(len(knots)):
        assert_equal(f.value(knots[i]), values[i])
        assert_equal(f.derivative(knots[i]), slopes[i])


def test_hermite_independent_segments_and_continuity() raises:
    var state = UInt64(20261222)
    var knots = List[Float64]()
    var values = List[Float64]()
    var slopes = List[Float64]()
    var x = Float64(1)
    for _ in range(129):
        state = state * 6364136223846793005 + 1442695040888963407
        x += Float64(1 + Int(state >> 60)) / 8
        knots.append(x)
        values.append(Float64(Int(state >> 46) % 31 - 15))
        slopes.append(Float64(Int(state >> 30) % 33 - 16))
    var f = CubicHermite(knots, values, slopes)
    for i in range(len(knots) - 1):
        var a = knots[i]
        var b = knots[i + 1]
        var h = b - a
        var left = values[i]
        var m = slopes[i]
        # Independent power-basis solution of the end constraints.
        var secant = (values[i + 1] - left) / h
        var c = (3 * secant - 2 * m - slopes[i + 1]) / h
        var d = (m + slopes[i + 1] - 2 * secant) / (h * h)
        for j in range(33):
            var t = h * Float64(j) / 32
            _close(f.value(a + t), left + t * (m + t * (c + t * d)), 5e-13)
            _close(f.derivative(a + t), m + t * (2 * c + 3 * t * d), 5e-13)
        for side in range(2):
            var k = i + side
            var bits = bitcast[.uint64](knots[k])
            var adjacent = bitcast[.float64](
                bits + 1 if side == 0 else bits - 1
            )
            assert_true(abs(f.value(adjacent) - values[k]) < 1e-11)
            assert_true(abs(f.derivative(adjacent) - slopes[k]) < 1e-9)
    var copy = f.copy()
    var last = values[128]
    var m = slopes[128]
    knots.clear()
    values.clear()
    slopes.clear()
    assert_equal(copy.value(x), last)
    assert_equal(f.derivative(x), m)


def test_hermite_extreme_scaling() raises:
    var high = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[.float64](UInt64(1))
    var xs: List[Float64] = [0, 2]
    var y: List[Float64] = [-high, high]
    var m: List[Float64] = [high, high]
    var f = CubicHermite(xs, y, m)
    assert_equal(f.value(1), 0)
    assert_equal(f.derivative(1), high)
    xs[1] = 2 * tiny
    var g = CubicHermite(xs, y, m)
    assert_equal(g.value(tiny), 0)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = g.derivative(tiny)
    xs[1] = 4
    y[0] = high
    m[1] = -high
    var overflow = CubicHermite(xs, y, m)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = overflow.value(2)
    assert_equal(overflow.value(0), high)
    assert_equal(overflow.derivative(2), 0)
    xs[1] = 1
    y[0] = 0
    y[1] = 1e300
    m[0] = 0
    m[1] = 0
    var sharp = CubicHermite(xs, y, m)
    _close(sharp.value(1e-200) / 1e-100, 3)
    _close(sharp.derivative(1e-200) / 1e100, 6)


def test_hermite_errors_and_aliasing() raises:
    var x: List[Float64] = [0, 1, 2]
    var d = CubicHermite(x, x, x)
    assert_equal(d.derivative(1), 1)
    for n in range(3):
        with assert_raises(error=InterpolationError.invalid_shape):
            _ = CubicHermite(Span(x)[:n], x, x)
        with assert_raises(error=InterpolationError.invalid_shape):
            _ = CubicHermite(x, x, Span(x)[:n])
        if n < 2:
            with assert_raises(error=InterpolationError.invalid_shape):
                _ = CubicHermite(Span(x)[:n], Span(x)[:n], Span(x)[:n])
    for mid in [0.0, 2.0, -1.0, 3.0, inf[.float64](), nan[.float64]()]:
        var bad: List[Float64] = [0, mid, 2]
        with assert_raises(error=InterpolationError.invalid_axis):
            _ = CubicHermite(bad, x, x)
    for q in [inf[.float64](), nan[.float64](), -inf[.float64]()]:
        var bad: List[Float64] = [0, 1, q]
        with assert_raises(error=InterpolationError.nonfinite_data):
            _ = CubicHermite(x, bad, x)
        with assert_raises(error=InterpolationError.nonfinite_data):
            _ = CubicHermite(x, x, bad)
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = d.value(q)
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = d.derivative(q)
    for q in [-1.0, 2.0000000000000004]:
        with assert_raises(error=InterpolationError.out_of_domain):
            _ = d.value(q)
        with assert_raises(error=InterpolationError.out_of_domain):
            _ = d.derivative(q)


def test_spline_integrated_curvatures() raises:
    # Prescribe a continuous piecewise linear second derivative. Two
    # integrations give an independent spline without solving a system.
    var state = UInt64(20261222)
    for n in range(2, 51):
        for style in range(4):
            var c = List[Float64]()
            var v: List[Float64] = [-3]
            var s: List[Float64] = [2]
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var b = Float64(6 * (Int(state >> 60) - 8))
                if (i == 0 and style % 2 == 0) or (i == n - 1 and style < 2):
                    b = 0
                c.append(b)
                if i:
                    v.append(
                        v[i - 1] + s[i - 1] * 0.5 + (2 * c[i - 1] + b) / 24
                    )
                    s.append(s[i - 1] + (c[i - 1] + b) / 4)
            var left: Optional[Float64] = None
            var right: Optional[Float64] = None
            if style % 2:
                left = s[0]
            if style >= 2:
                right = s[n - 1]
            var f = UniformCubicSpline(v, 0.5, -1, left, right)
            for i in range(n):
                var x = Float64(i) / 2 - 1
                assert_equal(f.value(x), v[i])
                _close(f.derivative(x), s[i])
                if i == n - 1:
                    break
                for j in range(1, 8):
                    var t = Float64(j) / 16
                    var dc = c[i + 1] - c[i]
                    _close(
                        f.value(x + t),
                        v[i] + t * (s[i] + t * (c[i] / 2 + dc * t / 3)),
                    )
                    _close(f.derivative(x + t), s[i] + t * (c[i] + dc * t))


def test_spline_endpoint_sensitivity_and_affine() raises:
    var values = List[Float64](length=65, fill=7)
    var flat = UniformCubicSpline(values)
    var slope = UniformCubicSpline(values, left_slope=Float64(1))
    var previous = Float64(2)
    for i in range(65):
        var x = Float64(i)
        assert_equal(flat.derivative(x), 0)
        assert_equal(slope.value(x), 7)
        var magnitude = abs(slope.derivative(x))
        assert_true(magnitude < previous)
        previous = magnitude
        if i < 64:
            assert_equal(flat.value(x + 0.125), 7)
    assert_true(slope.value(0.5) > 7.1)
    assert_true(abs(slope.value(60.5) - 7) < 1e-14)
    var y: List[Float64] = [1, 5]
    var g = UniformCubicSpline(y, step=0.25, origin=-5)
    y.clear()
    var other = g.copy()
    for i in range(17):
        var x = Float64(i) / 64 - 5
        _close(g.value(x), 1 + Float64(i) / 4)
        _close(other.derivative(x), 16)
    var irregular: List[Float64] = [0, 4, 6, 8, 12]
    var shifted = UniformCubicSpline(irregular, 3, 1e16)
    for i in range(0, 13, 2):
        _close(shifted.value(1e16 + Float64(i)), Float64(i))
        _close(shifted.derivative(1e16 + Float64(i)), 1)


def test_spline_limits_and_errors() raises:
    var high = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[.float64](UInt64(1))
    var ys: List[Float64] = [-high, high]
    var scaled = UniformCubicSpline(ys, 4)
    _close(scaled.derivative(0) / high, 0.5)
    assert_true(abs(scaled.value(2) / high) < 1e-14)
    var sub: List[Float64] = [0, tiny, 2 * tiny]
    var small = UniformCubicSpline(sub)
    assert_equal(small.derivative(1), tiny)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = UniformCubicSpline(ys, tiny)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = UniformCubicSpline(Span(sub)[:2], 4)
    for n in [0, 1]:
        with assert_raises(error=InterpolationError.invalid_shape):
            _ = UniformCubicSpline(Span(ys)[:n])
    for step in [0.0, -1.0, inf[.float64](), nan[.float64]()]:
        with assert_raises(error=InterpolationError.invalid_axis):
            _ = UniformCubicSpline(ys, step)
    var bad: List[Float64] = [1, 2, nan[.float64]()]
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = UniformCubicSpline(bad)
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = UniformCubicSpline(ys, left_slope=inf[.float64]())
    with assert_raises(error=InterpolationError.nonfinite_data):
        _ = UniformCubicSpline(ys, right_slope=nan[.float64]())
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = scaled.value(-tiny)
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = scaled.derivative(5)
    with assert_raises(error=InterpolationError.nonfinite_argument):
        _ = scaled.value(nan[.float64]())


def _window_model(
    x: List[Float64], y: List[Float64], d: Int, q: Float64
) -> Float64:
    # Form each local Lagrange polynomial and its window factor explicitly.
    var numerator = Float64(0)
    var denominator = Float64(0)
    for start in range(len(x) - d):
        var term = Float64(1 if start % 2 == 0 else -1)
        var polynomial = Float64(0)
        for i in range(start, start + d + 1):
            term /= q - x[i]
            var basis = y[i]
            for j in range(start, start + d + 1):
                if i != j:
                    basis *= (q - x[j]) / (x[i] - x[j])
            polynomial += basis
        numerator += term * polynomial
        denominator += term
    return numerator / denominator


def test_rational_local_degrees() raises:
    var state = UInt64(20261222)
    for n in range(1, 13):
        var x = List[Float64]()
        var y = List[Float64]()
        for i in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            x.append(Float64(2 * i + Int(state >> 63)))
            y.append(Float64(Int(state >> 58) - 32) / 16)
        for degree in range(n):
            var f = BarycentricRational(x, y, degree)
            for i in range(n):
                assert_equal(f.value(x[i]), y[i])
                if i == n - 1:
                    continue
                for j in range(1, 8):
                    var q = x[i] + Float64(j) * (x[i + 1] - x[i]) / 8
                    _close(f.value(q), _window_model(x, y, degree, q), 2e-11)


def test_rational_cubic_knot_neighbors() raises:
    var xs: List[Float64] = [0.125, 0.5, 1, 1.25, 2, 2.25, 3, 4, 4.25]
    var ys = List[Float64]()
    for x in xs:
        ys.append(_cubic(x))
    for degree in range(3, len(xs)):
        var f = BarycentricRational(xs, ys, degree)
        for i in range(33, 1089):
            var q = Float64(i) / 256
            var expected = polynomial_evaluate[
                [Float64(-5), Float64(2), Float64(-3), Float64(1)]
            ](q)
            _close(f.value(q), expected, 2e-11)
        for i in range(len(xs)):
            var bits = bitcast[.uint64](xs[i])
            if i:
                var q = bitcast[.float64](bits - 1)
                _close(f.value(q), _cubic(q))
            if i + 1 < len(xs):
                var q = bitcast[.float64](bits + 1)
                _close(f.value(q), _cubic(q))


def test_rational_scaled_weights_and_ownership() raises:
    var tiny = bitcast[.float64](UInt64(1))
    for spacing in [tiny * 4, Float64(1e-250), Float64(1e250)]:
        var xs: List[Float64] = [0, spacing, 2 * spacing, 3 * spacing]
        var ys: List[Float64] = [0, 1, 4, 9]
        var a = BarycentricRational(xs, ys, 3)
        var b = a.copy()
        xs.clear()
        ys.clear()
        for i in range(13):
            var t = Float64(i) / 4
            _close(a.value(t * spacing), t * t)
            _close(b.value(t * spacing), t * t)
    var x: List[Float64] = [0, 1]
    var y: List[Float64] = [0, 1e300]
    var line = BarycentricRational(x, y, 1)
    _close(line.value(tiny) / (tiny * 1e300), 1)
    for i in range(2, 129):
        x.append(Float64(i))
        y.append(Float64(i))
    var unstable = BarycentricRational(x, y, 128)
    with assert_raises(error=InterpolationError.ill_conditioned):
        _ = unstable.value(0.5)
    assert_equal(unstable.value(1), y[1])


def test_rational_direct_and_scaled_agree() raises:
    for n in [2, 3, 7, 16, 31, 64, 127]:
        var x = List[Float64]()
        var y = List[Float64]()
        for i in range(n):
            x.append(Float64(3 * i + i % 2) / 4)
            y.append(Float64(17 * i % 15 - 7) / 8)
        for degree in range(min(n, 9)):
            var f = BarycentricRational(x, y, degree)
            for i in range(1, n):
                var q = x[i] - 0.125
                _close(f.value(q), f._query[True](q), 2e-12)
    var x: List[Float64] = [0, 1]
    var top = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var y: List[Float64] = [top, top]
    var f = BarycentricRational(x, y, 1)
    assert_equal(f.value(0.5), top)
    var small = bitcast[.float64](UInt64(1))
    var unit = BarycentricRational(x, x, 1)
    assert_equal(unit.value(small), small)
    assert_equal(unit.value(2 * small), 2 * small)


def test_rational_invalid_data_and_query() raises:
    var x: List[Float64] = [1, 2, 3]
    var y: List[Float64] = [2, 1, 1]
    var empty = List[Float64]()
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = BarycentricRational(empty, empty, 0)
    with assert_raises(error=InterpolationError.invalid_shape):
        _ = BarycentricRational(x, Span(y)[:2], 0)
    for degree in [Int.min, -1, 3, 4, Int.max]:
        with assert_raises(error=InterpolationError.invalid_degree):
            _ = BarycentricRational(x, y, degree)
    with assert_raises(error=InterpolationError.invalid_axis):
        _ = BarycentricRational(y, x, 1)
    var constant = BarycentricRational(x, y, 0)
    for q in [0.0, 3.0000000000000004]:
        with assert_raises(error=InterpolationError.out_of_domain):
            _ = constant.value(q)
    for q in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        y[2] = q
        with assert_raises(error=InterpolationError.nonfinite_argument):
            _ = constant.value(q)
        with assert_raises(error=InterpolationError.nonfinite_data):
            _ = BarycentricRational(x, y, 1)
        with assert_raises(error=InterpolationError.invalid_axis):
            _ = BarycentricRational(y, x, 1)


def test_sorted_hermite_knots_and_ties() raises:
    var knots: List[Float64] = [-5, -2.5, -1, 0, 0.125, 0.25, 2, 5.25]
    var values = List[Float64]()
    var slopes = List[Float64]()
    var points = List[Float64]()
    for x in knots:
        values.append(_cubic(x))
        slopes.append(_slope(x))
        for _ in range(3):
            points.append(x)
    for k in range(-640, 673):
        points.append(Float64(k) / 128)
    sort(points)
    var f = CubicHermite(knots, values, slopes)
    var before = points.copy()
    var batch = f.values_sorted(points)
    var gradient = f.derivatives_sorted(points)
    assert_equal(points, before)
    for i in range(len(points)):
        var q = points[i]
        var expected = polynomial_evaluate[
            [Float64(-5), Float64(2), Float64(-3), Float64(1)]
        ](q)
        _close(batch[i], expected)
        _close(gradient[i], _slope(q))
    batch[0] = 42
    assert_equal(f.value(-5), _cubic(-5))
    assert_equal(len(f.derivatives_sorted(points[:0])), 0)
    assert_equal(len(f.values_sorted(points[:0])), 0)


def test_sorted_hermite_against_independent_lookups() raises:
    var state = UInt64(20261222)
    for n in [2, 3, 7, 17, 257, 4097, 65537]:
        var xs = List[Float64]()
        var ys = List[Float64]()
        var ms = List[Float64]()
        var x = Float64(0)
        for i in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            xs.append(x)
            ys.append(
                -0.0 if i == 0 else Float64(Int(state >> 44) - 524288) / 79
            )
            ms.append(Float64(Int(state & 32767) - 16384) / 127)
            x += Float64(1 + Int(state >> 60)) / 16
        var f = CubicHermite(xs, ys, ms)
        for length in [1, 3, 1024]:
            var qs = List[Float64]()
            for _ in range(length):
                state = state * 6364136223846793005 + 1442695040888963407
                var j = Int(state >> 32) % (n - 1)
                var u = Float64(Int(state % 65)) / 64
                qs.append(xs[j] + (xs[j + 1] - xs[j]) * u)
            qs.append(xs[0])
            qs.append(xs[n - 1])
            qs.append(xs[n - 1])
            sort(qs)
            var actual = f.values_sorted(qs)
            var dy = f.derivatives_sorted(qs)
            for i in range(len(qs)):
                assert_equal(
                    bitcast[.uint64](actual[i]),
                    bitcast[.uint64](f.value(qs[i])),
                )
                assert_equal(
                    bitcast[.uint64](dy[i]),
                    bitcast[.uint64](f.derivative(qs[i])),
                )


def test_sorted_hermite_errors() raises:
    var x: List[Float64] = [0, 1, 2]
    var f = CubicHermite(x, x, x)
    var qs: List[Float64] = [0, 1, 1, 0.75, 2]
    with assert_raises(error=InterpolationError.decreasing_query):
        _ = f.values_sorted(qs)
    with assert_raises(error=InterpolationError.decreasing_query):
        _ = f.derivatives_sorted(qs)
    qs[3] = nan[.float64]()
    with assert_raises(error=InterpolationError.nonfinite_argument):
        _ = f.values_sorted(qs)
    qs[3] = -1
    with assert_raises(error=InterpolationError.out_of_domain):
        _ = f.derivatives_sorted(qs)
    qs[3] = 2
    assert_equal(f.values_sorted(qs), qs)
    var high = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var knots: List[Float64] = [0, 4]
    var data: List[Float64] = [high, high]
    var slopes: List[Float64] = [high, -high]
    var sharp = CubicHermite(knots, data, slopes)
    with assert_raises(error=InterpolationError.arithmetic_failure):
        _ = sharp.values_sorted(qs)
    assert_equal(sharp.values_sorted(knots), data)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
