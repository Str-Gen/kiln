from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import DynamicBitSet


def check(b: DynamicBitSet, m: List[Bool]) raises:
    var want = List[Int]()
    for i in range(len(m)):
        if m[i]:
            want.append(i)
    assert_equal(b.set_bits(), want)
    var pos = b.find_first()
    for i in want:
        assert_equal(pos, i)
        pos = b.find_next(pos)
    assert_equal(pos, len(m))
    assert_equal(b.find_next(Int.max), len(m))
    for i in range(len(m) + 1):
        var j = min(i + 1, len(m))
        while j < len(m) and not m[j]:
            j += 1
        assert_equal(b.find_next(i), j)


def test_navigation() raises:
    for n in [0, 1, 63, 64, 65, 127, 129, 257]:
        var b = DynamicBitSet(n)
        var m = List[Bool](length=n, fill=False)
        check(b, m)
        with assert_raises():
            _ = b.find_next(-1)
        for i in range(0, n, 7):
            b.set(i)
            m[i] = True
        check(b, m)
        var snapshot = b.set_bits()
        b.shift_left(64)
        for i in range(n - 1, -1, -1):
            m[i] = i >= 64 and m[i - 64]
        check(b, m)
        b.shift_right(1)
        for i in range(n):
            m[i] = i + 1 < n and m[i + 1]
        check(b, m)
        b.resize(n + 70, True)
        for _ in range(70):
            m.append(True)
        check(b, m)
        b.resize(n)
        check(b, List(m[:n]))
        assert_equal(len(snapshot), (n + 6) // 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
