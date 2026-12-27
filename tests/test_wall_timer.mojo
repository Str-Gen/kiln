from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import WallTimer, TimerError


def test_observation() raises:
    var t = WallTimer(50)
    assert_equal(t.elapsed(52), 2)
    assert_equal(t.elapsed(51), 1)
    assert_true(not t.is_stopped())
    var saved = t.copy()
    t.stop(66)
    t.stop(1000)
    assert_true(t.is_stopped())
    assert_equal(t.elapsed(1800), 16)
    assert_equal(saved.elapsed(1800), 1750)
    t.restart(-50)
    assert_equal(t.elapsed(0), 50)
    assert_true(not t.is_stopped())


def test_overflow_preserves_state() raises:
    var t = WallTimer(Int.min)
    with assert_raises(error=TimerError.overflow()):
        t.stop(0)
    assert_true(not t.is_stopped())
    assert_equal(t.elapsed(-1), Int.max)
    t.restart(42)
    with assert_raises(error=TimerError.backwards()):
        _ = t.elapsed(41)
    assert_equal(t.elapsed(42), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
