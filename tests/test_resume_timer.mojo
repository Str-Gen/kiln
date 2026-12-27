from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import WallTimer, TimerError


def test_intervals() raises:
    var t = WallTimer(0)
    var now = 0
    var total = 0
    for i in range(1000):
        t.resume(now)
        t.resume(now + 7)
        now += i % 17
        total += i % 17
        assert_equal(t.elapsed(now), total)
        t.stop(now)
        now += i % 29
        assert_equal(t.elapsed(now), total)


def test_checked_resume() raises:
    var t = WallTimer(Int.min)
    t.stop(-2)
    with assert_raises(error=TimerError.backwards()):
        t.resume(-3)
    assert_true(t.is_stopped())
    t.resume(0)
    with assert_raises(error=TimerError.overflow()):
        t.stop(2)
    assert_equal(t.elapsed(1), Int.max)
    t.stop(1)
    assert_equal(t.elapsed(Int.max), Int.max)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
