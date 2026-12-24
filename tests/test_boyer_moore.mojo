from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from datastructures import BoyerMoorePattern
from datastructures import KMPPattern


def _model(a: ImmSpan[UInt8, _], b: ImmSpan[UInt8, _], start: Int) -> List[Int]:
    var out = List[Int]()
    for i in range(start, len(a) - len(b) + 1):
        var j = 0
        while j < len(b) and a[i + j] == b[j]:
            j += 1
        if j == len(b):
            out.append(i)
    return out^


def _bytes(n: Int, value: Int) -> List[UInt8]:
    var out = List[UInt8]()
    for i in range(n):
        out.append(UInt8(255 * ((value >> i) & 1)))
    return out^


def test_exhaustive_offsets_and_overlaps() raises:
    for m in range(6):
        for x in range(1 << m):
            var b = _bytes(m, x)
            var bm = BoyerMoorePattern(b)
            var kmp = KMPPattern[UInt8](b)
            for n in range(8):
                for y in range(1 << n):
                    var a = _bytes(n, y)
                    for start in range(n + 1):
                        var expected = _model(a, b, start)
                        var k = kmp.find_all(Span(a)[start:])
                        assert_equal(len(k), len(expected))
                        for i in range(len(k)):
                            assert_equal(k[i] + start, expected[i])
                        var first = expected[0] if len(expected) else -1
                        assert_equal(bm.find_first(a, start).or_else(-1), first)
                        assert_equal(bm.find_all(a, start), expected)


def test_stdlib_and_invalid_starts() raises:
    var text = StringSpan("é🙂→東京\0é🙂")
    for literal in ["", "é", "🙂", "→", "東京", "\0é", "absent", "é🙂"]:
        var pattern = BoyerMoorePattern(literal)
        for start in range(text.byte_length() + 1):
            assert_equal(
                pattern.find_first[8](text, start), text.find(literal, start)
            )
        for bad in [Int.min, -1, text.byte_length() + 1, Int.max]:
            assert_false(pattern.find_first(text, bad))
            assert_equal(len(pattern.find_all[32](text, bad)), 0)


def test_copy_and_last_window() raises:
    var b: List[UInt8] = [255, 0, 7]
    var bm = BoyerMoorePattern(b)
    var copy = bm.copy()
    b.clear()
    var a: List[UInt8] = [88, 255, 1, 7, 255, 0, 7, 99]
    assert_equal(len(bm), 3)
    assert_equal(bm.find_first(Span(a)[1:7]).value(), 3)
    assert_equal(copy.find_first(a).value(), 4)
    assert_false(bm.find_first(Span(a)[:6]))


def test_reverse_block_mismatch_positions() raises:
    for size in [8, 9, 15, 16, 19, 31, 32, 33, 63, 64, 65, 123, 271]:
        var b = List[UInt8]()
        for i in range(size):
            b.append(UInt8((i * 41 + 33) % 239))
        var pattern = BoyerMoorePattern(b)
        for diff in range(size):
            var offset = diff % 7
            var data = List[UInt8](length=offset, fill=19)
            data.extend(Span(b))
            data.append(255)
            data.extend(Span(b))
            data[offset + diff] ^= 128
            var a = Span(data)[offset:]
            var expected = _model(a, b, 0)
            comptime for width in [1, 8, 16, 32, 64]:
                assert_equal(pattern.find_first[width](a).value(), expected[0])
                assert_equal(pattern.find_all[width](a), expected)


def test_periodic_fallback_keeps_every_hit() raises:
    var data = List[UInt8](length=8197, fill=97)
    var needle = List[UInt8](length=129, fill=97)
    var p = BoyerMoorePattern(needle)
    var expected = KMPPattern[UInt8](needle).find_all(data)
    comptime for width in [1, 8, 16, 32, 64]:
        var marker = -1
        var hits = List[Int]()
        _ = p._search[width, True](data, 0, hits, marker)
        assert_true(marker > 0 and marker < len(data) - len(needle))
        assert_equal(hits, expected)
        assert_equal(p.find_all[width](data, 75), _model(data, needle, 75))


def test_deterministic_binary_and_periodic_data() raises:
    var seed = UInt64(20261224)
    for i in range(800):
        var size = i % 103
        var data = List[UInt8]()
        var alphabet = 2 + i % 13
        for _ in range(267):
            seed = seed * 6364136223846793005 + 1442695040888963407
            data.append(UInt8((seed >> 32) % UInt64(alphabet)))
        var pos = (i * 17) % (267 - size)
        var b = Span(data)[pos : pos + size]
        var p = BoyerMoorePattern(b)
        var start = (i * 11) % 268
        var expected = _model(data, b, start)
        comptime for width in [1, 8, 16, 32, 64]:
            assert_equal(p.find_all[width](data, start), expected)
            assert_equal(
                p.find_first[width](data, start).or_else(-1),
                expected[0] if len(expected) else -1,
            )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
