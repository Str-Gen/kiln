from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import SobolSequence, SobolDirectionPolicy


struct AlternateDirections(SobolDirectionPolicy):
    comptime max_dimension = 4

    @staticmethod
    def polynomial(coordinate: Int) -> UInt64:
        return UInt64(3 if coordinate == 1 else 7 if coordinate == 2 else 11)

    @staticmethod
    def initial(coordinate: Int, column: Int) -> UInt64:
        return 1


struct BadDirections(SobolDirectionPolicy):
    comptime max_dimension = 2

    @staticmethod
    def polynomial(coordinate: Int) -> UInt64:
        return 3

    @staticmethod
    def initial(coordinate: Int, column: Int) -> UInt64:
        return 2


def test_known_prefix() raises:
    var s = SobolSequence[2, 4]()
    var x: Array[UInt64, 7] = [8, 12, 4, 6, 14, 10, 2]
    var y: Array[UInt64, 7] = [8, 4, 12, 6, 14, 2, 10]
    for i in range(7):
        var p = s.next_point()
        assert_equal(p[0], x[i])
        assert_equal(p[1], y[i])


def test_seek_and_exhaustion() raises:
    var a = SobolSequence[3, 8]()
    var b = a.copy()
    for n in range(255):
        var expected = a.next_point()
        b.seek(UInt64(n))
        var actual = b.next_point()
        for d in range(3):
            assert_equal(actual[d], expected[d])
    with assert_raises():
        _ = a.next_point()
    assert_equal(a.index(), UInt64(255))
    with assert_raises():
        a.seek(256)
    assert_equal(a.index(), UInt64(255))
    a.seek(0)
    assert_equal(a.next_point()[0], UInt64(128))
    var full = SobolSequence[1, 64]()
    full.seek(UInt64.max - 1)
    _ = full.next_point()
    with assert_raises():
        _ = full.next_point()


def test_direct_gray_model() raises:
    var a = SobolSequence[2, 16]()
    var b = SobolSequence[4, 16, AlternateDirections]()
    var direction = Array[UInt64, 16](fill=0)
    direction[0] = 1 << 15
    for k in range(1, 16):
        direction[k] = direction[k - 1] ^ (direction[k - 1] >> 1)
    for i in range(1, 4096):
        var gray = UInt64(i) ^ (UInt64(i) >> 1)
        var x = UInt64(0)
        var y = UInt64(0)
        for j in range(16):
            if gray >> UInt64(j) & 1:
                x ^= UInt64(1) << UInt64(15 - j)
                y ^= direction[j]
        var p = a.next_point()
        var q = b.next_point()
        assert_equal(p[0], x)
        assert_equal(q[0], x)
        assert_equal(p[1], y)
        for d in range(4):
            assert_true(q[d] < 65536)
    with assert_raises():
        _ = SobolSequence[2, 16, BadDirections]()
    with assert_raises():
        _ = SobolSequence[3, 1]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
