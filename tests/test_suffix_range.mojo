from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    SuffixArray,
    suffix_range,
    suffix_occurrences,
    KMPPattern,
)


def _check(a: List[UInt8], s: SuffixArray, p: List[UInt8]) raises:
    var expected = KMPPattern[UInt8](p).find_all(a)
    var lo, hi = suffix_range(s, Span(p))
    var l, h = suffix_range(s, p)
    assert_equal(l, lo)
    assert_equal(h, hi)
    var hits = suffix_occurrences(s, p)
    assert_equal(hits, suffix_occurrences(s, Span(p)))
    assert_true(0 <= lo and lo <= hi and hi <= len(a))
    if not len(p):
        assert_equal(lo, 0)
        assert_equal(hi, len(a))
        assert_equal(hits, expected)
    else:
        assert_equal(hi - lo, len(hits))
        for i in range(len(hits)):
            assert_equal(hits[i], s.suffix_at(lo + i))
        sort(hits)
        assert_equal(hits, expected)
    var before = 0
    var through = 0
    for i in range(len(a)):
        var j = 0
        while j < len(p) and i + j < len(a) and a[i + j] == p[j]:
            j += 1
        if j == len(p):
            through += 1
        elif i + j == len(a) or a[i + j] < p[j]:
            through += 1
            before += 1
    assert_equal(lo, before)
    assert_equal(hi, through)
    if len(a) > 0:

        def cmp(i: Int) {a, p} -> Int:
            for j in range(len(p)):
                if i + j == len(a):
                    return -1
                if a[i + j] != p[j]:
                    return Int(a[i + j]) - Int(p[j])
            return 0

        var rank = s.positions().binary_search_by(cmp)
        assert_equal(Bool(rank), hi > lo)
        if rank:
            assert_true(lo <= rank.value() and rank.value() < hi)


def test_all_binary_words_and_patterns() raises:
    for n in range(9):
        for x in range(1 << n):
            var a = List[UInt8](
                length=n, fill_with=lambda i: UInt8(255 * ((x >> i) & 1))
            )
            var s = SuffixArray(a)
            for m in range(6):
                for y in range(1 << m):
                    var p = List[UInt8](
                        length=m,
                        fill_with=lambda i: UInt8(255 * ((y >> i) & 1)),
                    )
                    _check(a, s, p)


def test_random_misses_and_substrings() raises:
    var seed = UInt64(8701)
    for n in range(1, 258):
        var a = List[UInt8]()
        for _ in range(n):
            seed = seed * 6364136223846793005 + 1442695040888963407
            a.append(UInt8((seed >> 32) % UInt64(n % 255 + 1)))
        var s = SuffixArray(a)
        for k in range(0, n, 17):
            var p = List[UInt8]()
            p.extend(a[k : min(k + 19, n)])
            _check(a, s, p)
            p.append(255)
            _check(a, s, p)
            p[0] = 255
            _check(a, s, p)


def test_periodic_and_guarded() raises:
    var a = List[UInt8](length=65537, fill=0)
    var s = SuffixArray(a)
    var p = List[UInt8](length=32770, fill=0)
    p[0] = 255
    p[len(p) - 1] = 255
    var lo, hi = suffix_range(s, p[1:32769])
    assert_equal(lo, 32767)
    assert_equal(hi, len(a))
    assert_equal(len(suffix_occurrences(s, p[1:32769])), 32770)
    var l, h = suffix_range(s, p[1:])
    assert_equal(l, len(a))
    assert_equal(h, l)
    assert_equal(p[0], UInt8(255))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
