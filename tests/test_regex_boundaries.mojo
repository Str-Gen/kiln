"""Byte boundaries use both neighbors even for offset search and capture replay."""

from std.collections import ImmSpan
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_raises,
    assert_equal,
)
from datastructures import ByteRegex, ByteRange, RegexError


def test_every_byte() raises:
    var alpha = String(
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
    )
    var b = ByteRegex("\\b.\\b")
    var other = ByteRegex("\\B.\\B")
    var chars = ByteRegex("\\w")
    for i in range(256):
        var byte = UInt8(i)
        var expected = byte in alpha.as_bytes()
        var one: List[UInt8] = [byte]
        assert_equal(b.full_match(one), expected)
        assert_equal(chars.full_match(one), expected)
        assert_equal(other.full_match(one), not expected)
    assert_false(ByteRegex("\\b").full_match(""))
    assert_true(ByteRegex("\\B").full_match(""))
    assert_true(ByteRegex("\\B..\\B").full_match("π"))


def test_every_start() raises:
    var alphabet: List[UInt8] = [97, 95, 0, 33]
    var split = ByteRegex("(\\b)")
    var inside = ByteRegex("(\\B)")
    for n in range(5):
        for k in range(4**n):
            var bytes: List[UInt8] = [65]
            var letters = List[Bool]()
            letters.append(False)
            for i in range(n):
                var digit = (k >> (i * 2)) & 3
                bytes.append(alphabet[digit])
                letters.append(digit < 2)
            letters.append(False)
            var data = ImmSpan(bytes)[1:]
            for start in range(n + 1):
                var yes = List[ByteRange]()
                var no = List[ByteRange]()
                for j in range(start, n + 1):
                    if letters[j] != letters[j + 1]:
                        yes.append(ByteRange(j, j))
                    else:
                        no.append(ByteRange(j, j))
                assert_equal(split.find_all(data, start), yes)
                assert_equal(inside.find_all(data, start), no)
                var hits = split.capture_all(data, start)
                assert_equal(len(hits), len(yes))
                for i in range(len(hits)):
                    assert_equal(hits[i].group(1).value(), yes[i])
                var first = inside.capture_first(data, start)
                assert_equal(Bool(first), Bool(no))
                if first:
                    assert_equal(first.value().group(1).value(), no[0])


def test_span_and_replacement() raises:
    var rx = ByteRegex("\\b(cat)\\b")
    assert_false(rx.find_first("scat", 1))
    var text = String("cat cat2 cat_cat cat!")
    var out = rx.replace_groups(text, "[$1]")
    assert_equal(
        String(unsafe_from_utf8=Span(out)), "[cat] cat2 cat_cat [cat]!"
    )
    var literal = ByteRegex("\\B(cat)\\B")
    var hit = literal.capture_first("xcatx", 1)
    assert_equal(hit.value().group(1).value(), ByteRange(1, 4))
    for n in range(62, 131):
        var raw = List[UInt8](length=n, fill=46)
        raw.extend("cat!cat2!cat".as_bytes())
        var data = ImmSpan(raw)[1:]
        var expected = [ByteRange(n - 1, n + 2), ByteRange(n + 8, n + 11)]
        assert_equal(rx.find_all(data), expected)
        assert_equal(rx.find_first(data).value(), expected[0])
        assert_equal(rx.capture_all(data)[1].group(1).value(), expected[1])


def test_errors() raises:
    with assert_raises(error=RegexError.quantifier(2)):
        _ = ByteRegex("\\b+")
    with assert_raises(error=RegexError.quantifier(4)):
        _ = ByteRegex("π\\B?")
    with assert_raises(error=RegexError.escape(1)):
        _ = ByteRegex("[\\b]")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
