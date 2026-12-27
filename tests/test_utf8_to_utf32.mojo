from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    utf8_to_utf32,
    UnicodePolicy,
    TextStreamError,
    TranscodeStatus,
)


def _check(
    x: List[UInt8],
    want: List[UInt32],
    policy: UnicodePolicy = UnicodePolicy.nowide,
) raises:
    comptime for w in [1, 2, 4, 8, 16]:
        var outp = List[UInt32](length=len(want) + 2, fill=17)
        var r = utf8_to_utf32[w](x, Span(outp)[1:], 0, policy)
        assert_equal(r.status, TranscodeStatus.complete)
        assert_equal(r.next, len(x))
        assert_equal(r.written, len(want))
        for i in range(len(want)):
            assert_equal(outp[i + 1], want[i])
        assert_equal(outp[0], 17)
        assert_equal(outp[len(want) + 1], 17)


def test_illegal_leads_and_consumption() raises:
    _check([], [])
    _check([0, 65, 255, 194, 88, 49], [0, 65, 65533, 65533, 49])
    _check([0xE2, 65, 66], [65533, 66])
    _check([0xE2, 65, 66], [65533, 65, 66], UnicodePolicy.replace)
    _check([0xF2, 0x80, 65, 90], [65533, 90])
    _check([0xF2, 0x80, 0x80, 65, 90], [65533, 90])
    _check([0xE0, 0x80, 0x80], [65533, 65533, 65533])
    _check([0xF4, 0x90, 0x80, 0x80], [65533, 65533, 65533, 65533])
    _check([0xED, 0xA0, 0x80], [65533, 65533, 65533])
    _check([0xE0, 0x80], [65533])
    _check([0xF0, 0x80, 65], [65533])
    _check([0xF0, 0x9F, 0x8D], [65533])
    _check([0xC0, 0xAF, 0xF5], [65533, 65533, 65533])


def test_scalar_boundaries() raises:
    _check(
        [
            0,
            127,
            194,
            128,
            223,
            191,
            224,
            160,
            128,
            239,
            191,
            191,
            240,
            144,
            128,
            128,
            244,
            143,
            191,
            191,
        ],
        [0, 127, 128, 2047, 2048, 65535, 65536, 1114111],
    )
    var bytes = List[UInt8](length=71, fill=45)
    var points = List[UInt32](length=71, fill=45)
    _check(bytes, points)
    for k in range(71):
        bytes[k] = 255
        points[k] = 65533
        _check(bytes, points)
        bytes[k] = 45
        points[k] = 45


def test_strict_and_full() raises:
    var x: List[UInt8] = [65, 0xF0, 0x9F, 65, 66]
    var dest = List[UInt32](length=2, fill=11)
    var r = utf8_to_utf32(x, Span(dest)[:1])
    assert_equal(r.status, TranscodeStatus.invalid_input)
    assert_equal(r.next, 1)
    var p = utf8_to_utf32(x, Span(dest)[:1], 0, UnicodePolicy.nowide)
    assert_equal(p.status, TranscodeStatus.output_full)
    assert_equal(p.next, 1)
    var q = utf8_to_utf32(x, Span(dest), p.next, UnicodePolicy.nowide)
    assert_equal(q.written, 2)
    assert_equal(dest[0], 65533)
    assert_equal(dest[1], 66)
    for i in [-1, 6, Int.max]:
        with assert_raises(error=TextStreamError.invalid_start()):
            _ = utf8_to_utf32(x, Span(dest), i)


def test_pinned_codepoints() raises:
    for text in [
        String(""),
        String("a\0é世😀\u0301\U0010ffff"),
        String("0123456789abcdef💧西"),
    ]:
        var view = StringSpan(text)
        var points = List[UInt32](length=view.count_codepoints(), fill=0)
        var r = utf8_to_utf32[16](view.as_bytes(), Span(points))
        assert_equal(r.status, TranscodeStatus.complete)
        assert_equal(r.written, len(points))
        var k = 0
        for c in view.codepoints():
            assert_equal(points[k], c.to_u32())
            k += 1


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
