"""Lazy fixed-length fields with explicit wrap, partial and zero rules."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ByteRange, OffsetError, offset_tokens
from token_ranges import check_ranges


def _check[
    wrap: Bool, partial: Bool
](x: ImmSpan[UInt8, _], sizes: ImmSpan[Int, _]) raises:
    var expect = List[ByteRange]()
    var cursor = 0
    for i in range(len(sizes) * (len(x) if wrap else 1)):
        if cursor == len(x):
            break
        var n = sizes[i % len(sizes)]
        if len(x) - cursor < n and not partial:
            break
        var end = cursor + min(len(x) - cursor, n)
        expect.append(ByteRange(cursor, end))
        cursor = end
    comptime for w in [1, 2, 4, 8]:
        check_ranges(offset_tokens[w, wrap, partial](x, sizes), expect)


def test_tail_policy() raises:
    var data = List[UInt8](length=135, fill=42)
    var plan: List[Int] = [133, 0, 2, 0, 3, 1, 0, 4, 0, 6]
    for n in range(len(data)):
        var row = data[1 : n + 1]
        comptime for wrap in [True, False]:
            comptime for partial in [True, False]:
                _check[wrap, partial](row, plan[1:])


def test_invalid_schedule() raises:
    var x = List[UInt8]()
    var lengths = List[Int](length=33, fill=0)
    for i in range(1, len(lengths)):
        lengths[i] = Int.min
        if i + 1 < len(lengths):
            lengths[i + 1] = -1
        comptime for w in [1, 2, 4, 8]:
            with assert_raises(error=OffsetError.negative(i - 1)):
                _ = offset_tokens[w](x, lengths[1:])
            with assert_raises(error=OffsetError.negative(i - 1)):
                _ = offset_tokens[w, False](x, lengths[1:])
        lengths[i] = 0
        if i + 1 < len(lengths):
            lengths[i + 1] = 0
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=OffsetError.empty()):
            _ = offset_tokens[w](x, lengths[0:0])
        with assert_raises(error=OffsetError.no_progress()):
            _ = offset_tokens[w](x, lengths)
        with assert_raises(error=OffsetError.no_progress()):
            _ = offset_tokens[w, True, False](x, lengths)
    x.append(1)
    _check[False, True](x, lengths)


def test_short_by_one() raises:
    var data: List[UInt8] = [1, 2]
    var widths: List[Int] = [3]
    var exact = List[ByteRange]()
    var last: List[ByteRange] = [ByteRange(0, 2)]
    check_ranges(offset_tokens[4, True, False](data, widths), exact)
    check_ranges(offset_tokens[4, True, True](data, widths), last)


def test_end_stops_before_zero_and_oversize() raises:
    var data: List[UInt8] = [1, 2, 3]
    var widths: List[Int] = [1, Int.max, 0, 3]
    _check[True, True](data, widths)
    _check[True, False](data, widths)
    widths[1] = 2
    var expected: List[ByteRange] = [ByteRange(0, 1), ByteRange(1, 3)]
    check_ranges(offset_tokens(data, widths), expected)
    var fields = offset_tokens(data, widths)
    data.clear()
    check_ranges(fields^, expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
