from std.collections import Counter
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IntegerAxis, IntegerHistogram


def _check(low: Int, high: Int) raises:
    var axis = IntegerAxis(low, high)
    var h = IntegerHistogram(low, high)
    var b = high - low
    assert_equal(axis.low(), low)
    assert_equal(axis.high(), high)
    assert_equal(len(axis), b)
    assert_equal(len(h), b)
    var probes: List[Int] = [
        Int.min,
        Int.min + 1,
        -1,
        0,
        1,
        Int.max - 1,
        Int.max,
        low,
        high - 1,
        high,
    ]
    for i in range(b):
        probes.append(low + i)
    if low > Int.min:
        probes.append(low - 1)
    var model = Counter[Int]()
    for i in range(512):
        var x = probes[(i * 13 + i // 5) % len(probes)]
        var expected = -1
        if x >= high:
            expected = b
        else:
            for j in range(b):
                if x == low + j:
                    expected = j
        assert_equal(axis.index(x), expected)
        assert_equal(h.index(x), expected)
        h.fill(x, UInt64(i % 7))
        model[expected] += i % 7
    for j in range(b):
        assert_equal(h[j], UInt64(model[j]))
    assert_equal(h.underflow(), UInt64(model[-1]))
    assert_equal(h.overflow(), UInt64(model[b]))
    var snapshot = h.copy()
    h.fill(low)
    assert_equal(h[0], snapshot[0] + 1)


def test_exact_signed_endpoints() raises:
    for size in range(1, 34):
        _check(Int.min, Int.min + size)
        _check(Int.max - size, Int.max)
        _check(-(size // 2), size - (size // 2))
    var wide = IntegerAxis(Int.min, -3)
    assert_equal(len(wide), Int.max - 2)
    assert_equal(wide.index(-4), Int.max - 3)
    assert_equal(wide.index(Int.max), len(wide))
    var other = IntegerAxis(2, Int.max)
    assert_equal(other.index(Int.min), -1)
    assert_equal(other.index(Int.max - 1), len(other) - 1)


def test_length_checks_before_allocation() raises:
    for pair in [
        (1, 1),
        (4, -3),
        (Int.min, 0),
        (Int.min, Int.max),
        (-1, Int.max),
        (0, Int.max),
        (1, Int.max),
    ]:
        with assert_raises():
            _ = IntegerAxis(pair[0], pair[1])
    with assert_raises():
        _ = IntegerHistogram(0, Int.max // 8 - 1)
    var h = IntegerHistogram(0, 1)
    for i in [Int.min, -1, 1, Int.max]:
        with assert_raises():
            _ = h[i]


def test_atomic_bin_overflow() raises:
    var h = IntegerHistogram(-1, 1)
    for x in [Int.min, -1, 0, Int.max]:
        h.fill(x, UInt64.max)
        h.fill(x, 0)
        var before = h._counts.copy()
        with assert_raises():
            h.fill(x)
        assert_equal(h._counts, before)
    assert_equal(h.underflow(), UInt64.max)
    assert_equal(h.overflow(), UInt64.max)
    assert_equal(h[0], UInt64.max)
    assert_equal(h[1], UInt64.max)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
