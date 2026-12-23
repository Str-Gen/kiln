from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import WaveletMatrix, MergeSortTree


def test_all_short_arrays_and_windows() raises:
    var limit = 1
    for n in range(7):
        for code in range(limit):
            var x = code
            var data = List[UInt64]()
            for _ in range(n):
                data.append(UInt64(x % 4))
                x //= 4
            var index = WaveletMatrix[2](data)
            assert_equal(len(index), n)
            for start in range(n + 1):
                for end in range(start, n + 1):
                    var model = List[UInt64]()
                    model.extend(data[start:end])
                    sort(model)
                    for k in range(len(model)):
                        assert_equal(index.kth(start, end, k), model[k])
                    for l in range(6):
                        var lt = 0
                        var eq = 0
                        for v in model:
                            lt += Int(v < UInt64(l))
                            eq += Int(v == UInt64(l))
                        assert_equal(
                            index.count_equal(start, end, UInt64(l)), eq
                        )
                        assert_equal(
                            index.count_less(start, end, UInt64(l)), lt
                        )
                        for r in range(l, 6):
                            var expected = 0
                            for v in model:
                                expected += Int(UInt64(l) <= v < UInt64(r))
                            assert_equal(
                                index.count(start, end, UInt64(l), UInt64(r)),
                                expected,
                            )
        limit *= 4


def _exercise[bits: Int]() raises:
    var state = UInt64(7001)
    var mask = UInt64.max >> UInt64(64 - bits)
    var original = List[UInt64](capacity=65537)
    for i in range(1025):
        state = state * 6364136223846793005 + 1442695040888963407
        original.append(
            mask if i % 7 == 0 else (UInt64(0) if i % 11 == 0 else state & mask)
        )
    var index = WaveletMatrix[bits](original)
    var other = MergeSortTree[UInt64](original)
    var copy = index.copy()
    var sub = WaveletMatrix[bits](original[1:1024])
    for l in [0, 1, 62, 63, 64, 65, 511, 512, 513, 1024]:
        for r in [l + 1, min(l + 63, 1025), min(l + 512, 1025), 1025]:
            var window = List[UInt64]()
            window.extend(original[l:r])
            sort(window)
            for k in [0, (r - l) // 2, r - l - 1]:
                assert_equal(index.kth(l, r, k), window[k])
                var value = window[k]
                assert_equal(
                    copy.count_equal(l, r, value),
                    other.count_equal(l, r, value),
                )
                assert_equal(
                    index.count(l, r, 0, value), other.count(l, r, 0, value)
                )
                assert_true(index.count_less(l, r, value) <= k)
                assert_true(
                    index.count_less(l, r, value)
                    + index.count_equal(l, r, value)
                    > k
                )
    with assert_raises():
        _ = index.kth(63, 513, 450)
    with assert_raises():
        _ = index.kth(513, 513, 0)
    comptime if bits < 64:
        assert_equal(index.count_equal(0, 1025, mask + 1), 0)
        assert_equal(index.count_less(0, 1025, mask + 1), 1025)
    original.clear()
    index = WaveletMatrix[bits](original)
    assert_equal(len(index), 0)
    assert_equal(copy.kth(0, 1025, 1024), mask)
    assert_equal(sub.kth(0, 1023, 0), 0)
    assert_equal(
        sub.count_less(0, 1023, UInt64.max),
        1023 - sub.count_equal(0, 1023, UInt64.max),
    )


def test_widths_and_block_boundaries() raises:
    _exercise[1]()
    _exercise[7]()
    _exercise[8]()
    _exercise[9]()
    _exercise[16]()
    _exercise[31]()
    _exercise[32]()
    _exercise[63]()
    _exercise[64]()


def test_bounds_missing_and_invalid_alphabets() raises:
    var data: List[UInt64] = [0, UInt64.max, 0, UInt64.max, UInt64(1) << 63]
    var t = WaveletMatrix[64](data)
    assert_equal(t.count_less(0, 5, UInt64.max), 3)
    assert_equal(t.kth(0, 5, 2), UInt64(1) << 63)
    assert_equal(t.count_equal(0, 5, UInt64.max), 2)
    for k in [Int.min, -1, 3, 4, Int.max]:
        with assert_raises():
            _ = t.kth(1, 4, k)
    for x in [Int.min, -1, 6, Int.max]:
        with assert_raises():
            _ = t.count(x, x, 0, 1)
        with assert_raises():
            _ = t.kth(0, x, 0)
        with assert_raises():
            _ = t.count_equal(x, 5, 0)
    with assert_raises():
        _ = t.count_less(4, 3, 0)
    with assert_raises():
        _ = t.count(3, 3, 1, 0)
    with assert_raises():
        _ = WaveletMatrix[63](data)
    data.clear()
    var empty = WaveletMatrix[1](data)
    with assert_raises():
        _ = empty.kth(0, 0, 0)
    data.append(2)
    with assert_raises():
        _ = WaveletMatrix[1](data)
    with assert_raises():
        _ = empty.count_less(0, 1, UInt64.max)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
