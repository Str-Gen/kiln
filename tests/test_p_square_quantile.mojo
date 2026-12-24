"""Five-marker invariants, independent ranks and scalar/SIMD agreement."""

from std.math import isfinite, inf, nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import PSquareQuantile, StatisticsError


def _markers[width: Int](s: PSquareQuantile[width]) raises:
    for j in range(width):
        assert_equal(s._position[0][j], 1)
        assert_equal(s._position[4][j], Float64(s.count()))
        assert_equal(s.estimate()[j], s._height[2][j])
        for i in range(4):
            assert_true(s._position[i + 1][j] > s._position[i][j])
            assert_true(s._height[i + 1][j] >= s._height[i][j])
            assert_true(isfinite(s._height[i][j]))
        assert_true(isfinite(s._height[4][j]))


def test_start_reset_and_copy() raises:
    var q = PSquareQuantile(0.9)
    for i in [3, 5, 2, 1, 4]:
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = q.estimate()
        q.update(Float64(i))
    _markers(q)
    assert_equal(q.estimate(), 3)
    var copy = q.copy()
    q.reset()
    assert_equal(q.count(), 0)
    assert_equal(q.probability(), 0.9)
    assert_equal(copy.estimate(), 3)
    for i in range(401):
        q.update(-4)
        if i >= 4:
            assert_equal(q.estimate(), -4)
            _markers(q)


def test_monotone_marker_trace() raises:
    var q = PSquareQuantile(0.5)
    for i in range(1, 5):
        q.update(Float64(i))
    var expected: List[Float64] = [3, 3, 3, 4, 5, 5, 6]
    for i in range(len(expected)):
        q.update(Float64(5 + i))
        assert_equal(q.estimate(), expected[i])
        _markers(q)
        for j in range(5):
            assert_equal(q._height[j], q._position[j])


def test_scalar_and_columns() raises:
    comptime for width in [1, 2, 4, 8]:
        var q = PSquareQuantile[width](0.75)
        var scalar = List[PSquareQuantile[1]]()
        for _ in range(width):
            scalar.append(PSquareQuantile(0.75))
        for i in range(2097):
            var x = SIMD[.float64, width](0)
            for j in range(width):
                var v = Float64(((i + j) * (i + 1) * 29) % 103 - j)
                if j % 3 == 1:
                    v = Float64(i)
                elif j % 3 == 2:
                    v = Float64(1 - i % 3)
                scalar[j].update(v)
                x[j] = v
            q.update(x)
            if i >= 4:
                _markers(q)
                for j in range(width):
                    assert_equal(q.estimate()[j], scalar[j].estimate())
                    for m in range(5):
                        assert_equal(q._position[m][j], scalar[j]._position[m])
                        assert_equal(q._height[m][j], scalar[j]._height[m])


def test_fixed_seed_rank_errors() raises:
    var data = List[Float64]()
    var seed = 173
    for _ in range(8191):
        seed = seed * 48271 % 2147483647
        data.append(Float64(seed))
    var exact = data.copy()
    sort(exact)
    for p in [
        Float64(0.05),
        Float64(0.25),
        Float64(0.5),
        Float64(0.75),
        Float64(0.95),
    ]:
        var q = PSquareQuantile(p)
        for x in data:
            q.update(x)
        var rank = 0
        while rank < len(exact) and exact[rank] < q.estimate():
            rank += 1
        assert_true(abs(Float64(rank) / Float64(len(exact)) - p) < 0.015)
        assert_equal(q._height[0], exact[0])
        assert_equal(q._height[4], exact[len(exact) - 1])


def test_extreme_interpolation() raises:
    var q = PSquareQuantile[2](0.1)
    for i in range(517):
        var x = Float64(-1.79e308) if i % 7 < 3 else Float64(1.79e308)
        q.update(SIMD[.float64, 2](x, -x))
        if i >= 4:
            _markers(q)


def test_invalid_and_overflow() raises:
    for p in [
        Float64(-0.2),
        Float64(0),
        Float64(1),
        Float64(1.1),
        nan[.float64](),
        inf[.float64](),
    ]:
        with assert_raises(error=StatisticsError.invalid_probability):
            _ = PSquareQuantile(p)
    var q = PSquareQuantile[2](0.5)
    for i in range(7):
        q.update(SIMD[.float64, 2](Float64(i), Float64(7 - i)))
    var before = q.copy()
    with assert_raises(error=StatisticsError.nonfinite_input):
        q.update(SIMD[.float64, 2](1, inf[.float64]()))
    assert_equal(q.count(), before.count())
    for i in range(5):
        assert_equal(q._position[i], before._position[i])
        assert_equal(q._height[i], before._height[i])
    q._count = 1 << 53
    with assert_raises(error=StatisticsError.count_overflow):
        q.update(SIMD[.float64, 2](0))
    assert_equal(q.estimate(), before.estimate())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
