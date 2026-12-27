from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, ceil
from datastructures import TailStats, StatisticsError


def test_every_prefix_matches_sorted_values() raises:
    for upper in [False, True]:
        var tail = TailStats(17, upper=upper)
        var all_values = List[Float64]()
        for k in range(401):
            var x = Float64(((k * 19 + k * k) % 31) - 17)
            all_values.append(x)
            tail.update(x)
            var q = tail.snapshot()
            var a = all_values.copy()
            sort(a)
            assert_equal(q.count(), k + 1)
            assert_equal(len(q), min(17, k + 1))
            for j in range(1, 17):
                var p = Float64(j) / 32
                var rank = Int(ceil(p * Float64(k + 1)))
                var prob = 1 - p if upper else p
                if rank <= len(q):
                    assert_equal(
                        q.quantile(prob), a[k + 1 - rank if upper else rank - 1]
                    )
                else:
                    with assert_raises(
                        error=StatisticsError.insufficient_samples
                    ):
                        _ = q.quantile(prob)


def test_snapshot_survives_updates_and_reset() raises:
    var t = TailStats(2)
    for k in [3, 0, 2, 1]:
        t.update(Float64(k))
    var q = t.snapshot()
    assert_equal(q.quantile(0.5), 1.0)
    var u = t.copy()
    u.update(-5)
    assert_equal(u.snapshot().quantile(0.1), -5.0)
    assert_equal(t.count(), 4)
    t.reset()
    assert_equal(t.count(), 0)
    assert_equal(q.quantile(0.25), 0.0)


def test_invalid_queries_and_updates() raises:
    for cap in [-1, 0, Int.max]:
        with assert_raises(error=StatisticsError.invalid_window):
            _ = TailStats(cap)
    var t = TailStats(1)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = t.snapshot().quantile(0.5)
    for x in [inf[DType.float64](), nan[DType.float64]()]:
        with assert_raises(error=StatisticsError.nonfinite_input):
            t.update(x)
    assert_equal(t.count(), 0)
    t.update(6)
    for p in [
        Float64(-1),
        Float64(0),
        Float64(1),
        Float64(2),
        nan[DType.float64](),
    ]:
        with assert_raises(error=StatisticsError.invalid_probability):
            _ = t.snapshot().quantile(p)
    assert_equal(t.snapshot().quantile(0.5), 6.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
