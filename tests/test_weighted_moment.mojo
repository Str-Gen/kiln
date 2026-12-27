from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf
from datastructures import weighted_moment, StatisticsError


def test_integer_repetitions_and_odd_powers() raises:
    var xs = List[Float64]()
    var ws = List[Float64]()
    for k in range(33):
        xs.append(Float64(k % 9 - 5) / 4)
        ws.append(Float64((k + 4) % 7))
        comptime for degree in [0, 1, 2, 3, 4, 7, 16, 32]:
            var n = 0
            var sum = Float64(0)
            for i in range(k + 1):
                var p = Float64(1)
                for _ in range(degree):
                    p *= xs[i]
                for _ in range(Int(ws[i])):
                    sum += p
                    n += 1
            var expected = sum / Float64(n)
            comptime for w in [1, 2, 4, 8]:
                var value = weighted_moment[degree, w](xs, ws)
                assert_true(
                    abs(value - expected) <= 1e-12 * max(1.0, abs(expected))
                )


def test_cancellation_and_weight_rescaling() raises:
    var x: List[Float64] = [1e17, 1, -1e17, 3]
    var w: List[Float64] = [1, 1, 1, 1]
    var scaled: List[Float64] = [1e140, 1e140, 1e140, 1e140]
    assert_equal(weighted_moment[1](x, w), 1.0)
    assert_equal(weighted_moment[1, 4](x, scaled), 1.0)
    var extreme: List[Float64] = [1e200, 2]
    var skip: List[Float64] = [0, 2]
    assert_equal(weighted_moment[4, 2](extreme, skip), 16.0)


def test_errors_and_inactive_lanes() raises:
    var v: List[Float64] = [1, 2]
    var w: List[Float64] = [0, 0]
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = weighted_moment[1, 2](v, w)
    with assert_raises(error=StatisticsError.length_mismatch):
        _ = weighted_moment[1](v, List[Float64]())
    w[1] = -1
    with assert_raises(error=StatisticsError.invalid_weight):
        _ = weighted_moment[2, 2](v, w)
    w[1] = 1
    v[0] = nan[DType.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = weighted_moment[0, 2](v, w)
    v[0] = 1
    v[1] = 1e200
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        _ = weighted_moment[3](v, w)
    w[0] = inf[DType.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = weighted_moment[1](v, w)


def test_tiny_normalized_weights_and_large_finite_power() raises:
    var x: List[Float64] = [0, 1e308]
    var w: List[Float64] = [1e308, 1e-200]
    # The normalized second weight alone is below the binary64 range.
    comptime for width in [1, 2, 4, 8]:
        assert_true(abs(weighted_moment[1, width](x, w) / 1e-200 - 1) < 1e-14)
    w[1] = 1e308
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        _ = weighted_moment[0, 2](x, w)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
