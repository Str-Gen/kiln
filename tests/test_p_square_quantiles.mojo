from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, nan, isfinite
from datastructures import PSquareQuantiles, PSquareQuantile, StatisticsError


def test_single_probability_matches_five_markers() raises:
    for p in [Float64(0.01), Float64(0.25), Float64(0.5), Float64(0.9)]:
        var ps: List[Float64] = [p]
        var q = PSquareQuantiles(ps)
        var one = PSquareQuantile(p)
        var s = UInt64(20261227)
        for i in range(4099):
            s = s * 6364136223846793005 + 1442695040888963407
            var x = Float64(Int((s >> 26) % 47) - 23)
            q.update(x)
            one.update(x)
            assert_equal(q.ready(), i >= 4)
            if q.ready():
                assert_equal(q.estimate(), one.estimate())


def test_initial_ranks_and_persistent_copy() raises:
    var p: List[Float64] = [0.1, 0.5, 0.9]
    var a = PSquareQuantiles(p)
    p.clear()
    assert_equal(a.probability(2), 0.9)
    assert_equal(len(a), 3)
    for i in [3, 0, 1, 8, 7, 5, 4, 6]:
        a.update(Float64(i))
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = a.estimate()
    a.update(2)
    assert_equal(a.count(), 9)
    for i in range(3):
        assert_equal(a.estimate(i), Float64(2 * i + 2))
    var b = a.copy()
    for i in range(9, 201):
        a.update(Float64(i))
    for i in range(3):
        assert_true(abs(a.estimate(i) - 200 * a.probability(i)) <= 2)
    a.reset()
    assert_equal(a.count(), 0)
    assert_equal(b.count(), 9)
    assert_equal(b.estimate(1), 4.0)


def test_invalid_probabilities_and_atomic_rejection() raises:
    var p = List[Float64]()
    with assert_raises(error=StatisticsError.invalid_probability):
        _ = PSquareQuantiles(p)
    for x in [
        Float64(0),
        Float64(1),
        Float64(-0.2),
        inf[.float64](),
        nan[.float64](),
    ]:
        p.append(x)
        with assert_raises(error=StatisticsError.invalid_probability):
            _ = PSquareQuantiles(p)
        p.clear()
    p.append(0.5)
    p.append(0.5)
    with assert_raises(error=StatisticsError.invalid_probability):
        _ = PSquareQuantiles(p)
    p[1] = 0.25
    with assert_raises(error=StatisticsError.invalid_probability):
        _ = PSquareQuantiles(p)
    p[1] = 0.75
    var a = PSquareQuantiles(p)
    for _ in range(12):
        a.update(9)
    with assert_raises(error=StatisticsError.nonfinite_input):
        a.update(nan[.float64]())
    with assert_raises(error=StatisticsError.invalid_probability):
        _ = a.estimate(-1)
    with assert_raises(error=StatisticsError.invalid_probability):
        _ = a.probability(2)
    assert_equal(a.count(), 12)
    assert_equal(a.estimate(1), 9.0)


def test_extreme_rows_stay_finite() raises:
    var p: List[Float64] = [0.25, 0.5, 0.75]
    var q = PSquareQuantiles(p)
    for i in range(2048):
        q.update(Float64(-1.7e308) if i % 7 < 3 else Float64(1.7e308))
        if q.ready():
            assert_true(isfinite(q.estimate(1)))
            assert_true(
                q.estimate(0) <= q.estimate(1)
                and q.estimate(1) <= q.estimate(2)
            )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
