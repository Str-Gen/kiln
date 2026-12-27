from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import ProgressDisplay, TimerError


def test_every_threshold() raises:
    for n in range(1, 245):
        var outp = String()
        var p = ProgressDisplay(n, outp)
        var prefix = outp.byte_length()
        for i in range(1, n + 1):
            p.advance(outp)
            assert_equal(p.count(), i)
            assert_equal(
                outp.byte_length() - prefix, 52 if i == n else i * 50 // n
            )
        assert_true(outp.endswith("*\n"))
        p.advance(outp, 0)
        assert_equal(outp.byte_length(), prefix + 52)
        p.restart(1, outp)
        assert_equal(p.count(), 0)
        p.advance(outp)
        assert_equal(outp.byte_length(), 2 * (prefix + 52))


def test_huge_and_failures() raises:
    var s = String()
    with assert_raises(error=TimerError.total()):
        _ = ProgressDisplay(0, s)
    assert_equal(s, "")
    var p = ProgressDisplay(Int.max, s)
    var size = s.byte_length()
    p.advance(s, Int.max // 2)
    assert_equal(s.byte_length(), size + 24)
    with assert_raises(error=TimerError.increment()):
        p.advance(s, Int.max)
    with assert_raises(error=TimerError.increment()):
        p.advance(s, -1)
    with assert_raises(error=TimerError.total()):
        p.restart(-1, s)
    assert_equal(p.count(), Int.max // 2)
    assert_equal(s.byte_length(), size + 24)
    p.advance(s, Int.max - p.count())
    assert_equal(s.byte_length(), size + 52)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
