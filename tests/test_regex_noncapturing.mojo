"""Grouping without extra capture tags in both scanning directions."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from std.collections import ImmSpan
from datastructures import ByteRegex, ByteRange, RegexError
from regex_model import word


def test_numbering_and_references() raises:
    var rx = ByteRegex("(?:x)((?:a(b)))(?:c)(d)")
    assert_equal(rx.group_count(), 3)
    assert_equal(rx.group_info(1).pattern, ByteRange(5, 15))
    assert_equal(rx.group_info(2).pattern, ByteRange(10, 13))
    assert_equal(rx.group_info(3).pattern, ByteRange(20, 23))
    assert_equal(rx.group_info(1).parent, 0)
    assert_equal(rx.group_info(2).parent, 1)
    assert_equal(rx.group_info(3).parent, 0)
    var result = rx.replace_groups("zxabcd", "$3$2$1")
    assert_equal(String(unsafe_from_utf8=Span(result)), "zdbab")
    var bare = ByteRegex("(?:ab)(?:c)")
    assert_equal(bare.group_count(), 0)
    var text = String("zabcabc")
    assert_equal(bare.find_first(text).value().start, text.find("abc").value())
    assert_equal(bare.find_all(text), [ByteRange(1, 4), ByteRange(4, 7)])
    with assert_raises():
        _ = bare.replace_groups("abc", "$1")


def test_small_language() raises:
    var rx = ByteRegex("(?:(a)|b)+(?:c)?")
    for k in range(1093):
        var raw = word(k)
        var data = ImmSpan(raw)[1:]
        var i = 0
        var last = -1
        while i < len(data) and data[i] != 99:
            if data[i] == 97:
                last = i
            i += 1
        var ok = i > 0 and i + 1 >= len(data)
        assert_equal(rx.full_match(data), ok)
        var captured = rx.capture_full(data)
        assert_equal(Bool(captured), ok)
        if ok:
            var a = captured.value().group(1)
            assert_equal(Bool(a), last >= 0)
            if a:
                assert_equal(a.value(), ByteRange(last, last + 1))
        var spans = List[ByteRange]()
        i = 0
        while i < len(data):
            if data[i] == 99:
                i += 1
                continue
            var start = i
            while i < len(data) and data[i] != 99:
                i += 1
            if i < len(data):
                i += 1
            spans.append(ByteRange(start, i))
        assert_equal(rx.find_all(data), spans)


def test_empty_raw_and_depth() raises:
    var rx = ByteRegex("(?:(a?))*")
    var hit = rx.capture_full("")
    assert_equal(hit.value().group(1).value(), ByteRange(0, 0))
    assert_equal(rx.find_all("baa"), [ByteRange(0, 0), ByteRange(1, 3)])
    var raw: List[UInt8] = [40, 63, 58, 0, 124, 255, 41, 43]
    var compiled = ByteRegex(raw)
    raw.clear()
    var bytes: List[UInt8] = [0, 255, 0]
    assert_true(compiled.full_match(bytes))
    assert_false(compiled.full_match(""))
    var deep = String()
    for _ in range(12000):
        deep.write("(?:")
    deep.write("(a)")
    for _ in range(12000):
        deep.write(")")
    var nested = ByteRegex(deep)
    assert_equal(nested.group_count(), 1)
    assert_equal(nested.group_info(1).parent, 0)
    assert_true(nested.full_match("a"))


def test_diagnostics() raises:
    with assert_raises(error=RegexError.empty_branch(3)):
        _ = ByteRegex("(?:)")
    with assert_raises(error=RegexError.empty_branch(5)):
        _ = ByteRegex("(?:a|)")
    with assert_raises(error=RegexError.group(2)):
        _ = ByteRegex("π(?:a")
    with assert_raises(error=RegexError.quantifier(1)):
        _ = ByteRegex("(?=a)")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
