from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import log, atan, inf, nan
from datastructures import (
    cohen_acceleration,
    cohen_acceleration_columns,
    SeriesError,
)


def test_small_rational_transform() raises:
    var v: List[Float64] = [3, 5, 7]
    assert_equal(cohen_acceleration[1](Span(v)[:1]), 2.0)
    # D2 = 17, coefficients 16, -8. D3 = 99, coefficients 98,-80,32.
    assert_true(
        abs(cohen_acceleration[2](Span(v)[:2]) - 8 / Float64(17)) < 1e-15
    )
    assert_true(abs(cohen_acceleration[3](v) - 118 / Float64(99)) < 1e-15)


def test_analytic_series() raises:
    var harmonic = List[Float64]()
    var odd = List[Float64]()
    for i in range(40):
        harmonic.append(1 / Float64(i + 1))
        odd.append(1 / Float64(2 * i + 1))
    comptime for n in [22, 23, 32, 40]:
        var a = cohen_acceleration[n](Span(harmonic)[:n])
        var b = cohen_acceleration[n](Span(odd)[:n])
        assert_true(abs(a - log(Float64(2))) < 1e-14)
        assert_true(abs(b - atan(Float64(1))) < 1e-14)
        comptime for width in [2, 4, 8]:
            assert_equal(cohen_acceleration[n, width](Span(harmonic)[:n]), a)
            assert_equal(cohen_acceleration[n, width](Span(odd)[:n]), b)


def test_tails_and_offset() raises:
    var buf = List[Float64]()
    for i in range(70):
        buf.append(Float64((i * 97 + 11) % 1024) / 8)
    comptime for n in [1, 2, 7, 8, 9, 17, 22, 39]:
        for start in range(8):
            var data = Span(buf)[start : start + n]
            var ref1 = cohen_acceleration[n](data)
            comptime for width in [2, 4, 8]:
                assert_equal(cohen_acceleration[n, width](data), ref1)


def test_invalid_magnitude_and_length() raises:
    var v = List[Float64](length=22, fill=0)
    assert_equal(cohen_acceleration(v), 0.0)
    with assert_raises(error=SeriesError.invalid_shape()):
        _ = cohen_acceleration[8](v)
    v[7] = -1
    with assert_raises(error=SeriesError.negative_magnitude(7)):
        _ = cohen_acceleration[22, 8](v)
    v[7] = inf[DType.float64]()
    with assert_raises(error=SeriesError.nonfinite_term(7)):
        _ = cohen_acceleration(v)


def test_scaled_accumulation_and_error_order() raises:
    var x = List[Float64](length=22, fill=0)
    x[0] = Float64.max_finite * 0.75
    x[2] = x[0]
    x[3] = x[0]
    var expected = cohen_acceleration(x)
    assert_true(
        expected / Float64.max_finite > 0.74
        and expected / Float64.max_finite < 0.76
    )
    assert_equal(cohen_acceleration[22, 4](x), expected)
    x[3] = 0
    with assert_raises(error=SeriesError.arithmetic_range(21)):
        _ = cohen_acceleration[22, 8](x)
    x[16] = -1
    x[17] = nan[DType.float64]()
    with assert_raises(error=SeriesError.negative_magnitude(16)):
        _ = cohen_acceleration[22, 8](x)


comptime _W = SIMD[DType.int128, 1]


def _binomial(n: Int, k: Int) -> _W:
    var result = _W(1)
    for i in range(1, k + 1):
        result = result * _W(n + 1 - i) // _W(i)
    return result


def test_binomial_weights() raises:
    # Each unit input selects one coefficient of the linear transform.
    # This independent expansion uses binomials and signed suffix sums.
    comptime for n in [1, 3, 7, 16, 22, 33, 40]:
        var a = List[_W]()
        var d = _W(0)
        var power = _W(1)
        for k in range(n + 1):
            var x = power * _W(n) * _binomial(n + k, 2 * k) // _W(n + k)
            d += x
            a.append(x)
            power *= 4
        var unit = List[Float64](length=n, fill=0)
        var suffix = _W(0)
        for i in reversed(range(n)):
            suffix += a[i + 1]
            var weight = Float64(suffix) / Float64(d)
            unit[i] = 1
            var got = cohen_acceleration[n, 4](unit)
            assert_equal(got, -weight if i % 2 else weight)
            unit[i] = 0


def test_column_transform_matches_single_series() raises:
    comptime for n in [1, 7, 22, 40]:
        for columns in range(20):
            var data = List[Float64]()
            data.append(-1)
            for i in range(n):
                for j in range(columns):
                    data.append(1 / Float64(1 + (j + 1) * i))
            var expected = List[Float64]()
            for j in range(columns):
                var magnitudes = List[Float64]()
                for i in range(n):
                    magnitudes.append(data[1 + i * columns + j])
                expected.append(cohen_acceleration[n](magnitudes))
            comptime for w in [1, 2, 4, 8]:
                var got = cohen_acceleration_columns[n, w](Span(data)[1:])
                assert_equal(len(got), columns)
                for j in range(columns):
                    assert_equal(got[j], expected[j])


def test_column_transform_faults() raises:
    var data = List[Float64](length=22 * 9, fill=0)
    var huge = Float64.max_finite * 0.75
    data[2] = huge
    data[20] = huge
    data[29] = huge
    data[3] = 0.5
    comptime for w in [1, 2, 4, 8]:
        var got = cohen_acceleration_columns[22, w](data)
        assert_true(
            got[2] / Float64.max_finite > 0.74
            and got[2] / Float64.max_finite < 0.76
        )
        assert_equal(got[3], Float64(0.5))
        with assert_raises(error=SeriesError.invalid_shape()):
            _ = cohen_acceleration_columns[22, w](Span(data)[1:])
        data[29] = 0
        with assert_raises(error=SeriesError.arithmetic_range(21 * 9 + 2)):
            _ = cohen_acceleration_columns[22, w](data)
        data[9] = -1
        data[8] = inf[DType.float64]()
        with assert_raises(error=SeriesError.nonfinite_term(8)):
            _ = cohen_acceleration_columns[22, w](data)
        data[8] = 0
        with assert_raises(error=SeriesError.negative_magnitude(9)):
            _ = cohen_acceleration_columns[22, w](data)
        data[9] = 0
        data[29] = huge


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
