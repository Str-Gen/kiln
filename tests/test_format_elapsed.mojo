from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import format_elapsed, TimerError


def test_rounding_and_literals() raises:
    assert_equal(format_elapsed(0), "0.000000")
    assert_equal(format_elapsed(500000000, 0), "0")
    assert_equal(format_elapsed(1500000000, 0), "2")
    assert_equal(format_elapsed(2500000000, 0), "2")
    assert_equal(format_elapsed(999999999, 8), "1.00000000")
    assert_equal(format_elapsed(1000000005, 8), "1.00000000")
    assert_equal(format_elapsed(1000000015, 8), "1.00000002")
    assert_equal(
        format_elapsed(7, 9, "é%w+%w:%u%"), "é0.000000007+0.000000007:%u%"
    )
    assert_equal(format_elapsed(Int.max, 9), "9223372036.854775807")
    assert_equal(format_elapsed(Int.max, 0), "9223372037")
    assert_equal(format_elapsed(1, 1, ""), "")


def test_invalid() raises:
    with assert_raises(error=TimerError.negative_duration()):
        _ = format_elapsed(-1)
    for k in [-1, 10, Int.max]:
        with assert_raises(error=TimerError.precision()):
            _ = format_elapsed(0, k)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
