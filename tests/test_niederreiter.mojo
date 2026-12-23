from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import NiederreiterSequence


def test_known_prefix() raises:
    var s = NiederreiterSequence[2, 4]()
    var x: Array[UInt64, 7] = [8, 12, 4, 6, 14, 10, 2]
    var y: Array[UInt64, 7] = [8, 4, 12, 6, 14, 2, 10]
    for i in range(7):
        var p = s.next_point()
        assert_equal(p[0], x[i])
        assert_equal(p[1], y[i])


def test_direct_gray_model() raises:
    var a = NiederreiterSequence[4, 10]()
    var b = a.copy()
    var directions = Array[Array[UInt64, 4], 10](fill=Array[UInt64, 4](fill=0))
    # Direction columns are isolated by a single bit transition.
    for k in range(10):
        b.seek((UInt64(1) << UInt64(k)) - 1)
        var previous = Array[UInt64, 4](fill=0)
        if k != 0:
            var c = a.copy()
            c.seek((UInt64(1) << UInt64(k)) - 2)
            previous = c.next_point()
        var high = b.next_point()
        for d in range(4):
            directions[k][d] = high[d] ^ previous[d]
    for i in range(1, 1024):
        var p = a.next_point()
        var gray = UInt64(i) ^ (UInt64(i) >> 1)
        for d in range(4):
            var value = UInt64(0)
            for k in range(10):
                if gray >> UInt64(k) & 1:
                    value ^= directions[k][d]
            assert_equal(p[d], value)
        b.seek(UInt64(i - 1))
        var q = b.next_point()
        for d in range(4):
            assert_equal(p[d], q[d])
    with assert_raises():
        _ = a.next_point()
    with assert_raises():
        a.seek(1024)
    assert_equal(a.index(), UInt64(1023))


def test_dimensions_and_full_width() raises:
    var a = NiederreiterSequence[64, 64]()
    var p = a.next_point()
    assert_equal(p[0], UInt64(1) << 63)
    assert_equal(p[1], UInt64(1) << 63)
    assert_equal(p[2], UInt64(3) << 62)
    var b = a.copy()
    for _ in range(32):
        var expected = a.next_point()
        b.seek(a.index() - 1)
        var actual = b.next_point()
        for d in range(64):
            assert_equal(actual[d], expected[d])
    a.seek(UInt64.max - 1)
    _ = a.next_point()
    with assert_raises():
        _ = a.next_point()
    var one = NiederreiterSequence[3, 1]()
    _ = one.next_point()
    with assert_raises():
        _ = one.next_point()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
