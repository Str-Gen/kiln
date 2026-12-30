"""Dense semantics, empty equality and preserved endpoint identities."""
from std.collections.interval import Interval
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import ContinuousInterval, IntervalBounds
from continuous_interval_model import mask, policy, cases


def test_endpoint_policies() raises:
    for code in range(4):
        var p = policy(code)
        assert_equal(p.includes_lower(), code % 2 == 1)
        assert_equal(p.includes_upper(), code >= 2)
        for a in range(-4, 5):
            for b in range(-4, 5):
                var x = ContinuousInterval(a, b, p)
                var m = mask(a, b, code)
                assert_equal(x.is_empty(), m == 0)
                assert_equal(Bool(x), m != 0)
                # One gap bit represents a continuum. Only even ticks are points.
                assert_equal(
                    x.is_singleton(), (m & 0x15555) != 0 and (m & (m - 1)) == 0
                )
                assert_equal(x.lower(), a)
                assert_equal(x.upper(), b)
                assert_equal(x.bounds(), p)
                if a <= b and code == 1:
                    var y = Interval(a, b)
                    assert_equal(x.lower(), y.start)
                    assert_equal(x.upper(), y.end)
                    assert_equal(Bool(x), Bool(y))
                    assert_true(x == ContinuousInterval(a, b))


def test_set_equality() raises:
    var all = cases()
    for a in all:
        for b in all:
            assert_equal(a[0] == b[0], a[1] == b[1])
    var gap = ContinuousInterval(Int.max - 1, Int.max, IntervalBounds.open)
    assert_true(gap != ContinuousInterval(Int.max, Int.min))
    var s = ContinuousInterval(String("A"), String("Z"))
    var t = s.copy()
    s = ContinuousInterval(String("b"), String("b"))
    assert_equal(t.lower(), "A")
    assert_true(s.is_empty())


@fieldwise_init
struct Key(Comparable, Movable):
    var rank: Int

    def __lt__(self, other: Self) -> Bool:
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank


def test_move_only() raises:
    var x = ContinuousInterval(Key(-1), Key(0), IntervalBounds.left_open)
    var y = x^
    assert_equal(y.lower().rank, -1)
    assert_equal(y.upper().rank, 0)
    assert_true(y.overlaps(ContinuousInterval(Key(0), Key(1))))
    assert_true(
        y == ContinuousInterval(Key(-1), Key(0), IntervalBounds.left_open)
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
