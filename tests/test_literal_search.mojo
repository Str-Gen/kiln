"""Nonoverlapping byte offsets from a reusable literal, including gaps."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal
from datastructures import (
    ByteRange,
    BoyerMoorePattern,
    literal_matches,
    split_literal,
)
from token_ranges import check_ranges


def _check(x: ImmSpan[UInt8, _], needle: ImmSpan[UInt8, _]) raises:
    var compiled = BoyerMoorePattern(needle)
    var hits = List[ByteRange]()
    var fields = List[ByteRange]()
    var first = 0
    var i = 0
    while len(needle) > 0 and i <= len(x) - len(needle):
        if x[i : i + len(needle)] == needle:
            hits.append(ByteRange(i, i + len(needle)))
            fields.append(ByteRange(first, i))
            i += len(needle)
            first = i
        else:
            i += 1
    fields.append(ByteRange(first, len(x)))
    comptime for w in [1, 8, 16, 32, 64]:
        check_ranges(literal_matches[w](x, compiled), hits)
        check_ranges(split_literal[w](x, compiled), fields)


def test_periods_and_boundaries() raises:
    var data: List[UInt8] = [99]
    for n in range(137):
        var x = ImmSpan(data)[1:]
        for m in [0, 1, 2, 3, 7, 8, 9, 16, 17, 31, 32, 33, 64, 65]:
            if len(x) >= m:
                _check(x, x[:m])
        data.append(UInt8(255 * (n % 2)))


def test_stdlib_find_and_split() raises:
    var row = StringSpan("::a::::b::c::")
    var sep = StringSpan("::")
    var plan = BoyerMoorePattern(sep)
    var fields = row.split(sep)
    var matches = literal_matches[32](row.as_bytes(), plan)
    var i = 0
    for part in split_literal[8](row.as_bytes(), plan):
        var field = row.as_bytes()[part.start : part.stop]
        assert_equal(field, fields[i].as_bytes())
        if i < len(fields) - 1:
            var pos = row.find(sep, part.start).value()
            assert_equal(next(matches), ByteRange(pos, pos + 2))
        i += 1
    assert_equal(i, len(fields))


def test_empty_oversize_and_overlap() raises:
    for s in [
        "",
        "a",
        "aa",
        "aaa",
        "aaaaa",
        "abababa",
        "aaa\0aaaa",
        "β::β::",
        "ééé",
    ]:
        var row = StringSpan(s).as_bytes()
        for d in [
            "",
            "a",
            "aa",
            "aaa",
            "aba",
            "\0",
            "β",
            "::",
            "é",
            "longer than the row",
        ]:
            _check(row, StringSpan(d).as_bytes())


def test_stop_and_resume() raises:
    var row = List[UInt8](length=4099, fill=0)
    var pat = BoyerMoorePattern(row[:3])
    var ranges = literal_matches[64](row[1:], pat)
    for i in range(63):
        assert_equal(next(ranges), ByteRange(3 * i, 3 * i + 3))
    var fields = split_literal[32](row, pat)
    var detached = next(fields)
    assert_equal(next(fields), ByteRange(3, 3))
    assert_equal(next(fields), ByteRange(6, 6))
    row.clear()
    assert_equal(detached, ByteRange(0, 0))


def test_long_fallback_and_reuse() raises:
    var needle = List[UInt8](length=67, fill=0)
    needle[1] = 7
    var pat = BoyerMoorePattern(needle)
    var data = List[UInt8](length=4099, fill=0)
    _check(data, needle)
    data.extend(ImmSpan(needle))
    data.extend(ImmSpan(needle))
    _check(data, needle)
    var hits = literal_matches[64](data, pat)
    assert_equal(next(hits), ByteRange(4099, 4166))
    assert_equal(next(hits), ByteRange(4166, 4233))
    var more = literal_matches[8](needle, pat)
    assert_equal(next(more), ByteRange(0, 67))


def test_sparse_and_adjacent_single_bytes() raises:
    var row = List[UInt8](length=2050, fill=0)
    var pat: List[UInt8] = [255]
    _check(row[1:], pat)
    for i in [
        1,
        2,
        31,
        32,
        63,
        64,
        65,
        66,
        128,
        132,
        255,
        258,
        514,
        1024,
        2048,
        2049,
    ]:
        row[i] = 255
    _check(row[1:], pat)
    for i in range(len(row)):
        row[i] = UInt8(255 if i % 7 else 0)
    _check(row[1:], pat)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
