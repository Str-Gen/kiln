from std.collections import Span
from std.testing import TestSuite, assert_equal
from datastructures import utf16_to_utf8, UnicodePolicy, TranscodeStatus


def _check(
    x: List[UInt16],
    want: List[UInt8],
    policy: UnicodePolicy = UnicodePolicy.nowide,
) raises:
    comptime for w in [1, 2, 4, 8, 16]:
        var dest = List[UInt8](length=len(want), fill=0)
        var r = utf16_to_utf8[w](x, Span(dest), 0, policy)
        assert_equal(r.status, TranscodeStatus.complete)
        assert_equal(r.next, len(x))
        assert_equal(r.written, len(want))
        assert_equal(dest, want)


def test_surrogates() raises:
    _check([0xD800, 65, 66], [239, 191, 189, 66])
    _check([0xD800, 65, 66], [239, 191, 189, 65, 66], UnicodePolicy.replace)
    _check([0xDC00, 65, 66], [239, 191, 189, 65, 66])
    _check([0xD800, 0xD800, 0xDC00], [239, 191, 189, 239, 191, 189])
    _check([0xD800], [239, 191, 189])
    _check(
        [0xD800, 0xDC00, 0xDBFF, 0xDFFF],
        [240, 144, 128, 128, 244, 143, 191, 191],
    )
    _check(
        [0, 127, 128, 2047, 2048, 65535],
        [0, 127, 194, 128, 223, 191, 224, 160, 128, 239, 191, 191],
    )
    _check(List[UInt16](length=97, fill=65), List[UInt8](length=97, fill=65))


def test_capacity_and_restart() raises:
    var units: List[UInt16] = [65, 0xDBFF, 0xDFFF, 0xD800, 66, 67]
    var expected: List[UInt8] = [65, 244, 143, 191, 191, 239, 191, 189, 67]
    for cap in range(10):
        var dst = List[UInt8](length=10, fill=13)
        var a = utf16_to_utf8[4](
            units, Span(dst)[:cap], 0, UnicodePolicy.nowide
        )
        assert_equal(
            a.next,
            0 if cap
            == 0 else 1 if cap
            < 5 else 3 if cap
            < 8 else 5 if cap
            == 8 else 6,
        )
        assert_equal(dst[a.written], 13)
        var b = utf16_to_utf8[4](
            units, Span(dst)[a.written :], a.next, UnicodePolicy.nowide
        )
        assert_equal(a.written + b.written, 9)
        for i in range(9):
            assert_equal(dst[i], expected[i])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
