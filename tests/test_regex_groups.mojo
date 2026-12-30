"""Source-order numbering includes nested groups and ignores escaped syntax."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import ByteRegex, ByteRange, RegexError, RegexGroup


def _check(info: RegexGroup, parent: Int, start: Int, stop: Int) raises:
    assert_equal(info.parent, parent)
    assert_equal(info.pattern, ByteRange(start, stop))


def test_nested_and_escaped() raises:
    var rx = ByteRegex("π((a)(b|c))([()])\\(d\\)")
    assert_equal(rx.group_count(), 4)
    _check(rx.group_info(1), 0, 2, 12)
    _check(rx.group_info(2), 1, 3, 6)
    _check(rx.group_info(3), 1, 6, 11)
    _check(rx.group_info(4), 0, 12, 18)
    assert_true(rx.full_match("πac((d)"))
    var raw: List[UInt8] = [0, 40, 255, 41, 92, 40, 0]
    var compiled = ByteRegex(raw)
    raw.clear()
    _check(compiled.group_info(1), 0, 1, 4)


def test_literal_copy() raises:
    var s = String("head((a)b)(c)")
    var rx = ByteRegex(s)
    var copy = rx.copy()
    assert_equal(rx.group_count(), s.count("("))
    s = String("unrelated")
    assert_true(copy.full_match("headabc"))
    _check(copy.group_info(1), 0, 4, 10)
    _check(copy.group_info(2), 1, 5, 8)
    _check(copy.group_info(3), 0, 10, 13)
    for k in [Int.min, -1, 0, 4, Int.max]:
        with assert_raises(error=RegexError.invalid_capture(k)):
            _ = copy.group_info(k)
    for p in ["", "abc", "\\x28\\x29", "[()]", "\\(a\\)"]:
        var none = ByteRegex(p)
        assert_equal(none.group_count(), 0)
        with assert_raises(error=RegexError.invalid_capture(1)):
            _ = none.group_info(1)
    assert_equal(s, String("unrelated"))


def test_sibling_forest() raises:
    for child in range(8):
        for depth in range(1, 9):
            var p = String("")
            for _ in range(depth):
                p += "("
            p += "x"
            for _ in range(child):
                p += "(ab)?"
            for _ in range(depth):
                p += ")"
            var rx = ByteRegex(p)
            assert_equal(rx.group_count(), p.count("("))
            assert_equal(rx.group_count(), depth + child)
            for i in range(depth):
                _check(rx.group_info(i + 1), i, i, p.byte_length() - i)
            for j in range(child):
                var pos = depth + 1 + j * 5
                _check(rx.group_info(depth + j + 1), depth, pos, pos + 4)


def test_deep_group_ids() raises:
    var n = 12000
    var pattern = List[UInt8](length=2 * n + 1, fill=41)
    for i in range(n):
        pattern[i] = 40
    pattern[n] = 97
    var rx = ByteRegex(pattern)
    assert_equal(rx.group_count(), n)
    for i in range(n):
        _check(rx.group_info(i + 1), i, i, 2 * n + 1 - i)
    assert_true(rx.full_match("a"))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
