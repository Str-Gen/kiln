from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    utf32_to_utf8,
    utf8_to_utf32,
    UnicodePolicy,
    TextStreamError,
    TranscodeStatus,
)


def test_every_scalar_round_trip() raises:
    var values = List[UInt32](capacity=4096)
    var back = List[UInt32](length=4096, fill=0)
    var bytes = List[UInt8](length=16384, fill=0)
    for start in range(0, 0x110000, 4096):
        values.clear()
        for i in range(start, start + 4096):
            if i < 0xD800 or i > 0xDFFF:
                values.append(UInt32(i))
        var a = utf32_to_utf8[8](values, Span(bytes), 0, UnicodePolicy.nowide)
        assert_equal(a.status, TranscodeStatus.complete)
        var b = utf8_to_utf32[4](bytes[: a.written], Span(back))
        assert_equal(b.written, len(values))
        var ok = True
        for i in range(len(values)):
            ok = ok and values[i] == back[i]
        assert_equal(ok, True)


def test_invalid_scalars_and_bounds() raises:
    var input: List[UInt32] = [0, 0xD800, 0xDFFF, 0x110000, 0xFFFFFFFF, 65]
    var outp = List[UInt8](length=15, fill=77)
    var result = utf32_to_utf8(input, Span(outp))
    assert_equal(result.status, TranscodeStatus.invalid_input)
    assert_equal(result.next, 1)
    assert_equal(result.written, 1)
    for cap in range(15):
        var dst = List[UInt8](length=16, fill=93)
        var r = utf32_to_utf8[4](
            input, Span(dst)[:cap], 0, UnicodePolicy.nowide
        )
        assert_equal(dst[r.written], 93)
        assert_equal(
            r.next, 0 if cap == 0 else 6 if cap == 14 else 1 + (cap - 1) // 3
        )
    var r = utf32_to_utf8(input, Span(outp), 0, UnicodePolicy.nowide)
    assert_equal(r.written, 14)
    var expected: List[UInt8] = [
        0,
        239,
        191,
        189,
        239,
        191,
        189,
        239,
        191,
        189,
        239,
        191,
        189,
        65,
        77,
    ]
    assert_equal(outp, expected)
    with assert_raises(error=TextStreamError.invalid_start()):
        _ = utf32_to_utf8(input, Span(outp), 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
