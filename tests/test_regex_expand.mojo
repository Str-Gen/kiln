"""Bounded capture expansion, sentinel-free byte spans and literal parity."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ByteRegex, RegexError
from regex_model import word


def _text(owned: List[UInt8]) -> String:
    return String(unsafe_from_utf8=ImmSpan(owned))


def test_reorder_and_escapes() raises:
    var rx = ByteRegex("(a)(b)?(c*)")
    assert_equal(
        _text(rx.replace_groups("xabc a", "$3[$2]$1-$$$0/$&")),
        "xc[b]a-$abc/abc []a-$a/a",
    )
    assert_equal(
        _text(rx.replace_groups("aa", "$$1${1}2\\$01", first_only=True)),
        "$1a2\\aa",
    )
    var many = ByteRegex("(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)(k)")
    assert_equal(
        _text(many.replace_groups("abcdefghijk", "$11$10${01}0$000")),
        "kja0abcdefghijk",
    )
    var empty = ByteRegex("(a)?(b*)")
    assert_equal(_text(empty.replace_groups("", "[$1$2]")), "[]")
    assert_equal(_text(empty.replace_groups("cabd", "[$2$1]")), "[]c[ba]d[]")
    assert_equal(_text(rx.replace_groups("abcaa", "", limit=0)), "")


def test_failed_expansion() raises:
    var rx = ByteRegex("(a)")
    for bad in [
        "?$$$",
        "?$$$2",
        "?$$$-1",
        "?$$$a",
        "?$$${}",
        "?$$${1",
        "?$$${1?}",
        "?$$$9999999999999999999999999999999999",
    ]:
        with assert_raises(error=RegexError.invalid_reference(3)):
            _ = rx.replace_groups("b", bad)
    with assert_raises(error=RegexError.invalid_limit()):
        _ = rx.replace_groups("", "$", limit=-1)
    with assert_raises(error=RegexError.too_large()):
        _ = rx.replace_groups("b", "$1", limit=0)
    with assert_raises(error=RegexError.too_large()):
        _ = rx.replace_groups("aa", "$1$1", first_only=True, limit=2)
    assert_equal(
        _text(rx.replace_groups("aa", "$1$1", first_only=True, limit=3)), "aaa"
    )


def test_every_word_and_limit() raises:
    var rx = ByteRegex("(a)(b)?")
    for k in range(1093):
        var raw = word(k)
        var data = ImmSpan(raw)[1:]
        for once in [True, False]:
            var expect = List[UInt8]()
            var i = 0
            var seen = False
            while i < len(data):
                if data[i] == 97 and not (once and seen):
                    seen = True
                    if i + 1 < len(data) and data[i + 1] == 98:
                        expect.append(98)
                        i += 1
                    expect.append(36)
                    expect.append(97)
                else:
                    expect.append(data[i])
                i += 1
            var fmt = StringSpan("$2$$$1").as_bytes()
            assert_equal(
                rx.replace_groups(
                    data, fmt, first_only=once, limit=len(expect)
                ),
                expect,
            )
            if len(expect):
                with assert_raises(error=RegexError.too_large()):
                    _ = rx.replace_groups(
                        data, fmt, first_only=once, limit=len(expect) - 1
                    )


def test_bytes_alias_and_stdlib() raises:
    var raw: List[UInt8] = [255, 0, 36, 49, 0]
    var rx = ByteRegex("(\\xFF\\x00)")
    var data = ImmSpan(raw)
    var result = rx.replace_groups(data, data[2:])
    raw.clear()
    var want: List[UInt8] = [255, 0, 0, 36, 49, 0]
    assert_equal(result, want)
    var text = String("☀aba|ababa|☀")
    for part in ["a", "aba", "missing", "☀"]:
        var literal = ByteRegex(part)
        var expected = String("$[") + part + "]"
        assert_equal(
            _text(literal.replace_groups(text, "$$[$&]")),
            text.replace(part, expected),
        )
        assert_equal(
            _text(literal.replace_groups(text, "#")), text.replace(part, "#")
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
