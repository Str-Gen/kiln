"""Independent polynomial and pointwise checks for interpolation."""

from std.math import inf, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import BilinearGrid, InterpolationError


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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
