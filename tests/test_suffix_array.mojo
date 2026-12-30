from std.bit import count_trailing_zeros
from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import SuffixArray, adjacent_lcp


def _check(text: List[UInt8]) raises:
    var s = SuffixArray(Span(text))
    var order = List[Int](length=len(text), fill_with=lambda i: i)

    def less(a: Int, b: Int) {text} -> Bool:
        var k = 0
        while a + k < len(text) and b + k < len(text):
            if text[a + k] != text[b + k]:
                return text[a + k] < text[b + k]
            k += 1
        return a > b

    sort[stable=True](order, less)
    assert_equal(len(s), len(text))
    assert_equal(len(s.text()), len(text))
    assert_equal(len(s.positions()), len(text))
    assert_equal(len(s.ranks()), len(text))
    var seen = Set[Int]()
    for i in range(len(text)):
        var p = s.suffix_at(i)
        assert_equal(s.text()[i], text[i])
        assert_equal(p, order[i])
        assert_equal(s.positions()[i], p)
        assert_equal(s.ranks()[p], i)
        assert_equal(s.rank_of(p), i)
        assert_equal(s.suffix_at(s.rank_of(i)), i)
        seen.add(p)
    assert_equal(len(seen), len(text))


def test_every_ternary_word_through_seven() raises:
    var count = 1
    for n in range(8):
        for code in range(count):
            var x = code
            var a = List[UInt8]()
            for _ in range(n):
                a.append(UInt8((x % 3) * 127))
                x //= 3
            _check(a)
        count *= 3


def test_all_byte_values_and_periodic_boundaries() raises:
    for n in [
        0,
        1,
        2,
        3,
        7,
        8,
        9,
        15,
        16,
        17,
        31,
        32,
        33,
        63,
        64,
        65,
        127,
        128,
        129,
        255,
        256,
        257,
        511,
        512,
        513,
    ]:
        for period in [1, 2, 3, 7, 31, 256]:
            var a = List[UInt8](
                length=n, fill_with=lambda j: UInt8((j % period) * 255 % 256)
            )
            _check(a)
            if n:
                a[n - 1] = 255
                _check(a)


def test_seeded_bytes_reversals_and_guards() raises:
    var seed = UInt64(8501)
    for n in range(384):
        var a = List[UInt8](capacity=n + 2)
        a.append(37)
        for _ in range(n):
            seed = seed * 6364136223846793005 + 1442695040888963407
            a.append(UInt8((seed >> 32) % UInt64(1 + n % 256)))
        a.append(91)
        var s = SuffixArray(a[1 : n + 1])
        assert_equal(a[0], UInt8(37))
        assert_equal(a[n + 1], UInt8(91))
        var bare = List[UInt8]()
        bare.extend(a[1 : n + 1])
        _check(bare)
        var copy = s.copy()
        a.clear()
        var t = SuffixArray(bare)
        for i in range(n):
            assert_equal(copy.suffix_at(i), t.suffix_at(i))
            assert_equal(copy.text()[i], bare[i])
        bare.reverse()
        _check(bare)


def test_long_zero_runs_and_checked_limits() raises:
    var n = 65537
    var a = List[UInt8](length=n, fill=0)
    var s = SuffixArray(a)
    for i in range(n):
        assert_equal(s.rank_of(i), n - 1 - i)
        assert_equal(s.suffix_at(i), n - 1 - i)
    a[0] = 255
    assert_equal(s.text()[0], UInt8(0))
    var empty = SuffixArray([])
    for i in [Int.min, -1, n, Int.max]:
        with assert_raises():
            _ = s.rank_of(i)
        with assert_raises():
            _ = s.suffix_at(i)
    with assert_raises():
        _ = empty.rank_of(0)
    with assert_raises():
        _ = empty.suffix_at(0)


def test_exact_snapshot_of_borrowed_storage() raises:
    var a = List[UInt8](capacity=65537)
    a.append(255)
    a.append(0)
    a.append(255)
    var s = SuffixArray(a)
    assert_true(s._text.capacity() <= 3)
    assert_equal(s.positions()[0], 1)
    assert_equal(s.positions()[1], 2)
    assert_equal(s.positions()[2], 0)


def test_long_words_by_linear_certificate() raises:
    # Checking an order by first bytes and tail ranks is independent of
    # induced sorting. Fibonacci words recurse through every level.
    var seed = UInt64(8502)
    for n in [4095, 46368, 100003]:
        for kind in range(5):
            var a = List[UInt8](capacity=n)
            var x = 0
            for i in range(n):
                seed = seed * 6364136223846793005 + 1442695040888963407
                if kind == 0:
                    # Rounding down (i+1)g - ig for g near the golden ratio.
                    x += 28657
                    a.append(UInt8(x // 46368))
                    x %= 46368
                elif kind == 1:
                    a.append(UInt8(seed >> 63))
                elif kind == 2:
                    a.append(UInt8(seed >> 56))
                elif kind == 3:
                    a.append(UInt8(i % 97 // 48) * 255)
                else:
                    # Ruler sequence, all block lengths two.
                    a.append(UInt8(count_trailing_zeros(i + 1)))
            var s = SuffixArray(a)
            _ = adjacent_lcp(s.text(), s.positions())
            for i in range(n):
                assert_equal(s.rank_of(s.suffix_at(i)), i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
