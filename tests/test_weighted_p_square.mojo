from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf
from datastructures import (
    WeightedPSquareQuantiles,
    PSquareQuantile,
    StatisticsError,
)


def test_paired_startup_and_ignored_rows() raises:
    var a = WeightedPSquareQuantiles(0.5)
    var samples: List[Float64] = [3, 1, 0, 5, 2]
    for v in samples:
        a.update(v, 1 + v)
        a.update(999, 0)
    assert_equal(a.count(), 5)
    assert_equal(a.total_weight(), 16.0)
    assert_equal(a.estimate(), 2.0)
    var expected: List[Float64] = [1, 3, 6, 10, 16]
    assert_equal(a._core._position, expected)
    a.reset()
    assert_equal(a.total_weight(), 0.0)
    assert_equal(a.count(), 0)
    assert_true(not a.ready())


def test_unit_weights_agree_with_unweighted_median() raises:
    var a = WeightedPSquareQuantiles(0.5)
    var b = PSquareQuantile(0.5)
    for k in range(5003):
        var x = Float64((k * 313) % 187)
        a.update(x, 1)
        b.update(x)
        if a.ready():
            assert_equal(a.estimate(), b.estimate())


def test_invalid_or_lost_weights_and_rollback() raises:
    var a = WeightedPSquareQuantiles(0.9)
    with assert_raises(error=StatisticsError.invalid_weight):
        a.update(0, -0.5)
    with assert_raises(error=StatisticsError.nonfinite_input):
        a.update(0, nan[.float64]())
    with assert_raises(error=StatisticsError.nonfinite_input):
        a.update(inf[.float64](), 0)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = a.estimate()
    for i in range(5):
        a.update(Float64(i), 1)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        a.update(1, 1e-300)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        a.update(1, 1e300)
    assert_equal(a.estimate(), 2.0)
    assert_equal(a.count(), 5)
    assert_equal(a.total_weight(), 5.0)
    var b = WeightedPSquareQuantiles(0.75)
    b.update(1, 1e-30)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        b.update(0, 1)
    assert_equal(b.count(), 1)


def test_weight_limit_in_both_orders() raises:
    for first in [Float64(0.5), Float64(9007199254740992)]:
        var q = WeightedPSquareQuantiles(0.5)
        q.update(1, first)
        with assert_raises(error=StatisticsError.arithmetic_overflow):
            q.update(2, 0.5 if first > 1 else 9007199254740992.0)
        assert_equal(q.total_weight(), first)
        assert_equal(q.count(), 1)
    var a = WeightedPSquareQuantiles(0.5)
    a.update(0, 9007199254740991.0)
    a.update(1, 1)
    assert_equal(a.total_weight(), 9007199254740992.0)


def test_late_rank_collision_rolls_back_all_columns() raises:
    comptime V = SIMD[DType.float64, 2]
    var q = WeightedPSquareQuantiles[2](0.5)
    for k in range(5):
        q.update(V(Float64(k)), 0.125)
    var saved = q.copy()
    # Only the second column inserts before the other markers.
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        q.update(V(9, -1), 4503599627370496.0)
    assert_equal(q.count(), saved.count())
    assert_equal(q.total_weight(), saved.total_weight())
    q.update(V(7, 3), 0.25)
    saved.update(V(7, 3), 0.25)
    for i in range(5):
        assert_true(q._core._height[i].eq(saved._core._height[i]).reduce_and())
        assert_true(
            q._core._position[i].eq(saved._core._position[i]).reduce_and()
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
