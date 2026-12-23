from std.testing import TestSuite, assert_equal, assert_true
from datastructures import SuffixArray, longest_repeated


def _check(a: List[UInt8]) raises:
    var length = 0
    var first = -1
    var second = -1
    for i in range(len(a)):
        for j in range(i + 1, len(a)):
            var k = 0
            while j + k < len(a) and a[i + k] == a[j + k]:
                k += 1
            var take = k > length
            if k == length and k:
                for t in range(k):
                    if a[i + t] != a[first + t]:
                        take = a[i + t] < a[first + t]
                        break
            if take:
                first = i
                second = j
                length = k
    var s = SuffixArray(a)
    var result = longest_repeated(s)
    assert_equal(Bool(result), length > 0)
    if result:
        var w = result.value()
        assert_equal(w.first, first)
        assert_equal(w.second, second)
        assert_equal(w.length, length)
        assert_true(
            0 <= w.first
            and w.first < w.second
            and w.second + w.length <= len(a)
        )
        for t in range(w.length):
            assert_equal(a[w.first + t], a[w.second + t])


def test_every_ternary_word_through_eight() raises:
    var count = 1
    for n in range(9):
        for x in range(count):
            var a = List[UInt8]()
            var bits = x
            for _ in range(n):
                a.append(UInt8((bits % 3) * 127))
                bits //= 3
            _check(a)
        count *= 3


def test_full_byte_alphabet_and_witness_ties() raises:
    _check(List[UInt8](length=256, fill_with=lambda i: UInt8(i)))
    _check([255, 0, 254, 0, 253, 0, 252, 0, 251])
    _check([4, 3, 4, 3, 0, 1, 2, 1, 2])
    _check([2, 0, 3, 0, 1, 0, 4])
    _check([0, 255, 1, 0, 255, 2, 0, 255, 0])
    _check([1, 1, 1, 1, 1, 1])


def test_very_long_periodic_overlap() raises:
    for p in [1, 2, 3, 31, 255, 256]:
        var a = List[UInt8](length=65537, fill_with=lambda i: UInt8(i % p))
        var s = SuffixArray(a)
        var w = longest_repeated(s).value()
        assert_equal(w.first, 0)
        assert_equal(w.second, p)
        assert_equal(w.length, len(a) - p)
        for t in range(w.length):
            assert_equal(a[w.first + t], a[w.second + t])


def test_seeded_mutations() raises:
    var seed = UInt64(8801)
    for n in range(191):
        var a = List[UInt8](capacity=n)
        for _ in range(n):
            seed = seed * 6364136223846793005 + 1442695040888963407
            a.append(UInt8((seed >> 32) % UInt64(1 + n % 256)))
        _check(a)
        if n > 1:
            a[n - 1] = a[0]
            _check(a)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
