"""Check one-pass byte offsets, remaining bounds and permanent exhaustion."""

from std.iter import Iterator, StopIteration
from std.testing import assert_equal
from datastructures import ByteRange


def check_ranges[
    I: Iterator
](var it: I, expected: List[ByteRange]) raises where conforms_to(
    I.Element, Deinitable
):
    comptime assert I.Element == ByteRange
    for i in range(len(expected)):
        var (lo, hi) = it.bounds()
        assert_equal(lo >= 0 and lo <= len(expected) - i, True)
        if hi:
            assert_equal(hi.value() >= len(expected) - i, True)
        var r = next(it)
        assert_equal(rebind[ByteRange](r), expected[i])
    for _ in range(2):
        var stopped = False
        try:
            _ = next(it)
        except StopIteration:
            stopped = True
        assert_equal(stopped, True)
        assert_equal(it.bounds()[0], 0)
        assert_equal(it.bounds()[1].value(), 0)
