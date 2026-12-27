from std.collections import Span
from std.testing import TestSuite, assert_equal
from datastructures import utf8_to_utf16, UnicodePolicy, TranscodeStatus


def test_utf16_capacity() raises:
    var raw: List[UInt8] = [65, 240, 144, 128, 128, 0xE2, 0x80, 66, 67]
    var expected: List[UInt16] = [65, 0xD800, 0xDC00, 65533, 67]
    var offsets: List[Int] = [0, 1, 1, 5, 8, 9]
    for cap in range(6):
        comptime for w in [1, 2, 4, 8, 16]:
            var dest = List[UInt16](length=6, fill=51)
            var a = utf8_to_utf16[w](
                raw, Span(dest)[:cap], 0, UnicodePolicy.nowide
            )
            assert_equal(a.next, offsets[cap])
            assert_equal(dest[a.written], 51)
            var b = utf8_to_utf16[w](
                raw, Span(dest)[a.written :], a.next, UnicodePolicy.nowide
            )
            assert_equal(b.status, TranscodeStatus.complete)
            assert_equal(a.written + b.written, 5)
            for i in range(5):
                assert_equal(dest[i], expected[i])


def test_unchanged_policies() raises:
    var raw = List[UInt8](length=63, fill=65)
    raw[17] = 0xE0
    var dest = List[UInt16](length=65, fill=0)
    comptime for w in [1, 2, 4, 8, 16]:
        var strict = utf8_to_utf16[w](raw, Span(dest))
        assert_equal(strict.status, TranscodeStatus.invalid_input)
        assert_equal(strict.next, 17)
        var a = utf8_to_utf16[w](raw, Span(dest), 0, UnicodePolicy.replace)
        assert_equal(a.written, 63)
        var b = utf8_to_utf16[w](raw, Span(dest), 0, UnicodePolicy.nowide)
        assert_equal(b.written, 62)
        assert_equal(dest[17], 65533)
        assert_equal(dest[18], 65)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
