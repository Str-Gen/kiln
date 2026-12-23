from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_raises,
    assert_almost_equal,
)
from datastructures import FaureSequence


def test_known_prefix() raises:
    var f = FaureSequence[2]()
    var x: Array[Float64, 8] = [0, 0.5, 0.25, 0.75, 0.125, 0.625, 0.375, 0.875]
    var y: Array[Float64, 8] = [0, 0.5, 0.75, 0.25, 0.625, 0.125, 0.375, 0.875]
    for i in range(8):
        var p = f.next_point()
        assert_equal(p[0], x[i])
        assert_equal(p[1], y[i])


def test_seek_and_boundaries() raises:
    assert_equal(FaureSequence[1].base, UInt64(2))
    assert_equal(FaureSequence[4].base, UInt64(5))
    assert_equal(FaureSequence[8].base, UInt64(11))
    var a = FaureSequence[4]()
    var b = a.copy()
    for i in range(256):
        var expected = a.next_point()
        b.seek(UInt64(i))
        var actual = b.next_point()
        for k in range(4):
            assert_equal(actual[k], expected[k])
            assert_true(0 <= actual[k] < 1)
    a.seek(UInt64.max)
    var last = a.next_point()
    for k in range(4):
        assert_true(0 <= last[k] < 1)
    with assert_raises():
        _ = a.next_point()
    a.seek(0)
    assert_equal(a.next_point()[0], 0.0)


def test_radical_inverse() raises:
    var a = FaureSequence[3]()
    for n in range(1024):
        var k = n
        var weight = Float64(1.0 / 3.0)
        var expected = Float64(0)
        while k > 0:
            expected += Float64(k % 3) * weight
            weight /= 3.0
            k //= 3
        assert_true(abs(a.next_point()[0] - expected) < 1e-14)


def test_direct_pascal_powers() raises:
    # The d-th Pascal transform has coefficients C(j,i)*d^(j-i).
    # Evaluate this direct formula rather than applying the matrix repeatedly.
    var engine = FaureSequence[3]()
    for index in range(512):
        var point = engine.next_point()
        var digits = Array[Int, 6](fill=0)
        var value = index
        for i in range(6):
            digits[i] = value % 3
            value //= 3
        for d in range(3):
            var expected = Float64(0)
            var weight = Float64(1)
            for i in range(6):
                var total = 0
                var binomial = 1
                var power = 1
                for j in range(i, 6):
                    total += digits[j] * binomial * power
                    binomial = binomial * (j + 1) // (j + 1 - i)
                    power *= d
                weight /= 3
                expected += Float64(total % 3) * weight
            assert_true(abs(point[d] - expected) < 1e-14)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
