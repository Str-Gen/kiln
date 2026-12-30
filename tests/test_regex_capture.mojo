"""Whole matches with typed offsets, rollback at forks and final iteration tags."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import ByteRegex, ByteRange, RegexMatch, RegexError
from regex_model import patterns, word, accepts


def _span(hit: RegexMatch, group: Int, start: Int, stop: Int) raises:
    assert_equal(hit.group(group).value(), ByteRange(start, stop))


def test_nested_exhaustive() raises:
    var rx = ByteRegex("((a*)b*)(c?)")
    for n in range(8):
        for k in range(3**n):
            var data = List[UInt8]()
            var code = k
            for _ in range(n):
                data.append(UInt8(97 + code % 3))
                code //= 3
            var i = 0
            while i < n and data[i] == 97:
                i += 1
            var j = i
            while j < n and data[j] == 98:
                j += 1
            var valid = j == n or (j + 1 == n and data[j] == 99)
            var found = rx.capture_full(data)
            assert_equal(Bool(found), valid)
            assert_equal(Bool(found), rx.full_match(data))
            if found:
                var hit = found.take()
                assert_equal(hit.group_count(), 3)
                assert_equal(hit.whole(), ByteRange(0, n))
                _span(hit, 0, 0, n)
                _span(hit, 1, 0, j)
                _span(hit, 2, 0, i)
                _span(hit, 3, j, n)


def _check(
    p: StringSpan, s: StringSpan, expected: List[Tuple[Int, Int]]
) raises:
    var rx = ByteRegex(p)
    var result = rx.capture_full(s)
    assert_true(Bool(result))
    var hit = result.take()
    assert_equal(hit.group_count(), len(expected))
    for k in range(len(expected)):
        var a, b = expected[k]
        if a < 0:
            assert_true(not hit.group(k + 1))
        else:
            _span(hit, k + 1, a, b)


def test_ordered_paths() raises:
    _check("(a|aa)(a?)", "aa", [(0, 1), (1, 2)])
    _check("(aa|a)(a)", "aa", [(0, 1), (1, 2)])
    _check("(a*)(a*)", "aaa", [(0, 3), (3, 3)])
    _check("(a*)(a)", "aaa", [(0, 2), (2, 3)])
    _check("((a)b|a)c", "ac", [(0, 1), (-1, -1)])
    _check("((a)|(b))+", "aba", [(2, 3), (2, 3), (1, 2)])
    _check("((a)?b)*", "abb", [(2, 3), (0, 1)])
    _check("(a?)*", "", [(0, 0)])
    _check("(a*)*", "aaa", [(0, 3)])
    _check("(^)(.*)($)", "π", [(0, 0), (0, 2), (2, 2)])
    _check("(.)[a-z](.)", "xaz", [(0, 1), (2, 3)])
    _check("(a(π)b)", "aπb", [(0, 4), (1, 3)])


def test_plain_and_binary() raises:
    var none = ByteRegex("")
    assert_true(not none.capture_full("x"))
    var hit = none.capture_full("")
    _span(hit.value(), 0, 0, 0)
    assert_equal(hit.value().group_count(), 0)
    var data: List[UInt8] = [255, 0, 1]
    var rx = ByteRegex("(.)((\\x00).)")
    var captured = rx.capture_full(data)
    var saved = captured.value().copy()
    data.clear()
    _span(saved, 1, 0, 1)
    _span(saved, 2, 1, 3)
    _span(saved, 3, 1, 2)
    for k in [-1, 4, Int.min, Int.max]:
        with assert_raises(error=RegexError.invalid_capture(k)):
            _ = saved.group(k)


def test_adversarial() raises:
    var rx = ByteRegex("^((a|aa|aaa)*|a?)*b$")
    var data = List[UInt8](length=4096, fill=97)
    assert_true(not rx.capture_full(data))
    data.append(98)
    var m = rx.capture_full(data)
    _span(m.value(), 0, 0, 4097)
    var depth = 4096
    var pattern = List[UInt8](length=depth * 2 + 1, fill=41)
    pattern[depth] = 97
    for i in range(depth):
        pattern[i] = 40
    var deep = ByteRegex(pattern)
    var hit = deep.capture_full("a")
    for i in range(depth + 1):
        _span(hit.value(), i, 0, 1)


def test_small_languages_with_capture() raises:
    var exprs = patterns()
    for m in range(len(exprs)):
        var rx = ByteRegex(exprs[m])
        for k in range(1093):
            var bytes = word(k)
            var data = ImmSpan(bytes)[1:]
            var hit = rx.capture_full(data)
            assert_equal(Bool(hit), accepts(m, data, 0, len(data)))
            if hit:
                _span(hit.value(), 0, 0, len(data))
                for i in range(1, rx.group_count() + 1):
                    var part = hit.value().group(i)
                    if part:
                        var span = part.value()
                        assert_true(0 <= span.start <= span.stop <= len(data))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
