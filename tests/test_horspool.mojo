"""Independent first-match model and KMP cross-checks."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from std.sys import simd_width_of
from datastructures import HorspoolPattern, KMPPattern


def _model(
    a: ImmSpan[UInt8, _], b: ImmSpan[UInt8, _], start: Int
) -> Optional[Int]:
    for i in range(start, len(a) - len(b) + 1):
        var j = 0
        while j < len(b) and a[i + j] == b[j]:
            j += 1
        if j == len(b):
            return i
    return None


def _bits(n: Int, x: Int) -> List[UInt8]:
    var a = List[UInt8]()
    for i in range(n):
        a.append(UInt8(255 * ((x >> i) & 1)))
    return a^


def test_exhaustive_offsets() raises:
    for m in range(6):
        for x in range(1 << m):
            var b = _bits(m, x)
            var pattern = HorspoolPattern(b)
            var kmp = KMPPattern[UInt8](b)
            for n in range(8):
                for y in range(1 << n):
                    var a = _bits(n, y)
                    for i in range(n + 1):
                        var expected = _model(a, b, i)
                        assert_equal(pattern.find_first(a, i), expected)
                        var hit = kmp.find_first(Span(a)[i:])
                        assert_equal(
                            hit.or_else(-1), expected.or_else(i - 1) - i
                        )


def test_text_and_invalid_offsets() raises:
    var text = StringSpan("é🙂→東京\0é🙂")
    for q in ["", "é", "🙂", "→", "東京", "\0é", "absent", "é🙂"]:
        var p = HorspoolPattern(q)
        for i in range(text.byte_length() + 1):
            assert_equal(p.find_first(text, i), text.find(q, i))
        for i in [Int.min, -1, text.byte_length() + 1, Int.max]:
            assert_false(p.find_first(text, i))


def test_snapshot_and_last_window() raises:
    var b = List[UInt8](capacity=4096)
    b.append(0)
    b.append(255)
    var p = HorspoolPattern(b)
    var copy = p.copy()
    b[0] = 1
    var a: List[UInt8] = [99, 0, 254, 0, 255, 88]
    assert_equal(len(p), 2)
    assert_equal(copy.find_first(Span(a)[1:5]).value(), 2)
    assert_false(p.find_first(Span(a)[1:4]))
    assert_equal(p.find_first(a).value(), 3)


def _width[
    width: Int
](a: ImmSpan[UInt8, _], b: ImmSpan[UInt8, _], start: Int) raises:
    var p = HorspoolPattern(b)
    var expected = _model(a, b, start)
    assert_equal(p.find_first[width](a, start), expected)


def test_unaligned_and_capped_shifts() raises:
    for m in [
        0,
        1,
        2,
        7,
        8,
        9,
        16,
        17,
        31,
        32,
        33,
        63,
        64,
        65,
        66,
        127,
        254,
        255,
        256,
        257,
        513,
    ]:
        var a = List[UInt8](length=3 * m + 81, fill=17)
        var b = List[UInt8](length=m + 1, fill=0)
        for i in range(m):
            b[i + 1] = UInt8((i * 37 + 128) % 256)
            a[len(a) - m + i] = b[i + 1]
        for offset in range(1, 66):
            var data = Span(a)[offset:]
            var key = Span(b)[1:]
            comptime for w in [1, 2, 4, 8, 16, 32, 64, simd_width_of[UInt8]()]:
                _width[w](data, key, offset % 7)
        if m:
            a[len(a) - m] = 0
            _width[simd_width_of[UInt8]()](a, Span(b)[1:], 1)


def test_budget_switch_and_late_hit() raises:
    var a = List[UInt8](length=16387, fill=97)
    var b = List[UInt8](length=129, fill=97)
    b[0] = 98
    var pattern = HorspoolPattern(b)
    for hit in range(2):
        if hit:
            a[len(a) - len(b)] = 98
        comptime for w in [1, 8, simd_width_of[UInt8]()]:
            var switched = -1
            var got = pattern._search[w](a, 3, switched)
            assert_equal(switched, 3 + (len(a) - 3) // 128)
            assert_equal(got, KMPPattern[UInt8](b).find_first(a))
            assert_equal(got.or_else(-1), len(a) - len(b) if hit else -1)
    var periodic = String("ab" * 4096)
    var q = String("cb" + "ab" * 80)
    assert_equal(
        HorspoolPattern(q).find_first[8](periodic, 1), periodic.find(q, 1)
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
