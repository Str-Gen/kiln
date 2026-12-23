from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import SuffixArray, adjacent_lcp


def _walk(a: List[UInt8], i: Int, j: Int) -> Int:
    var k = 0
    while i + k < len(a) and j + k < len(a) and a[i + k] == a[j + k]:
        k += 1
    return k


def _permutations(a: List[UInt8], mut p: List[Int], first: Int) raises -> Int:
    if first < len(p):
        var count = 0
        for j in range(first, len(p)):
            var tmp = p[j]
            p[j] = p[first]
            p[first] = tmp
            count += _permutations(a, p, first + 1)
            p[first] = p[j]
            p[j] = tmp
        return count
    var expected = List[Int](length=len(a), fill=0)
    var ordered = True
    for r in range(1, len(a)):
        var i = p[r - 1]
        var j = p[r]
        var k = _walk(a, i, j)
        expected[r] = k
        if j + k == len(a) or (i + k < len(a) and a[i + k] > a[j + k]):
            ordered = False
    if not ordered:
        with assert_raises():
            _ = adjacent_lcp(a, p)
        return 0
    assert_equal(adjacent_lcp(a, p), expected)
    var s = SuffixArray(a)
    assert_equal(adjacent_lcp(s), expected)
    assert_equal(adjacent_lcp(s.text(), s.positions()), expected)
    return 1


def test_permutations_of_every_short_binary_text() raises:
    for n in range(7):
        var p = List[Int](length=n, fill_with=lambda i: i)
        for mask in range(1 << n):
            var a = List[UInt8](
                length=n, fill_with=lambda i: UInt8(((mask >> i) & 1) * 255)
            )
            assert_equal(_permutations(a, p, 0), 1)


def test_reject_bad_length_duplicate_and_extremes() raises:
    var a: List[UInt8] = [0, 0, 1]
    var p: List[Int] = [0, 1, 2]
    with assert_raises():
        _ = adjacent_lcp(a, [0, 1])
    with assert_raises():
        _ = adjacent_lcp(a, [0, 1, 2, 3])
    for i in range(3):
        for j in [Int.min, -1, (i + 1) % 3, 3, Int.max]:
            p[i] = j
            with assert_raises():
                _ = adjacent_lcp(a, p)
            assert_equal(p[i], j)
        p[i] = i


def test_long_equal_and_offset_views() raises:
    var n = 65537
    var a = List[UInt8](length=n + 2, fill=0)
    a[0] = 29
    a[n + 1] = 255
    var p = List[Int](length=n + 2, fill_with=lambda i: n - i)
    var lcp = adjacent_lcp(a[1 : n + 1], p[1 : n + 1])
    assert_equal(len(lcp), n)
    for r in range(n):
        assert_equal(lcp[r], r)
    assert_equal(adjacent_lcp(SuffixArray(a[1 : n + 1])), lcp)
    assert_equal(p[0], n)
    assert_equal(p[n + 1], -1)


def test_random_alphabets() raises:
    var seed = UInt64(8601)
    for n in range(513):
        var a = List[UInt8]()
        for _ in range(n):
            seed = seed * 6364136223846793005 + 1442695040888963407
            a.append(UInt8((seed >> 32) % UInt64(1 + n % 256)))
        var s = SuffixArray(a)
        var lcp = adjacent_lcp(s)
        assert_equal(len(lcp), n)
        if n:
            assert_equal(lcp[0], 0)
        for r in range(1, n):
            assert_equal(lcp[r], _walk(a, s.suffix_at(r - 1), s.suffix_at(r)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
