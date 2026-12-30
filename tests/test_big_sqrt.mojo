from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import BigInt, BigIntError


def test_small_floor() raises:
    var expected = 0
    for i in range(4096):
        if (expected + 1) ** 2 <= i:
            expected += 1
        var r, t = BigInt(i).sqrt_rem()
        assert_equal(r.to_int(), expected)
        assert_equal(t.to_int(), i - expected * expected)


def test_neighbors_of_exact_squares() raises:
    var one = BigInt(1)
    for bits in [1, 15, 16, 31, 32, 63, 64, 65, 99, 127, 254, 512, 1025, 4096]:
        var u = (one << bits) + BigInt(127)
        var square = u * u
        var low, r = (square - one).sqrt_rem()
        assert_equal(low, u - one)
        assert_equal(r, low + low)
        var exact, t = square.sqrt_rem()
        assert_equal(exact, u)
        assert_equal(t, BigInt())
        var high, s = (square + u + u).sqrt_rem()
        assert_equal(high, u)
        assert_equal(s, u + u)
        assert_true(s < high + high + one)


def test_rejections_and_reconstruction() raises:
    with assert_raises[BigIntError]():
        _ = BigInt(-1).sqrt_rem()
    for i in range(1, 60):
        var n = BigInt.parse("123456789" * i)
        var r, t = n.sqrt_rem()
        assert_equal(r * r + t, n)
        assert_true(t >= BigInt() and t < r + r + BigInt(1))


def test_word_splits_and_maximum_carry() raises:
    var one = BigInt(1)
    for count in [
        62,
        63,
        64,
        65,
        66,
        95,
        96,
        97,
        126,
        127,
        128,
        129,
        130,
        255,
        256,
        257,
        511,
        512,
        513,
    ]:
        var u = one << count
        var root, rem = (u * u - one).sqrt_rem()
        assert_equal(root, u - one)
        assert_equal(rem, root + root)
        var r2, s2 = (u * u + one).sqrt_rem()
        assert_equal(r2, u)
        assert_equal(s2, one)


def test_long_radicands() raises:
    # Long enough for recursive division inside the root.
    var one = BigInt(1)
    for bits in [10240, 12289, 30011]:
        var u = (one << bits) - (one << (bits // 3)) + BigInt(12345)
        var square = u * u
        var low, r = (square - one).sqrt_rem()
        assert_equal(low, u - one)
        assert_equal(r, low + low)
        var high, s = (square + u + u).sqrt_rem()
        assert_equal(high, u)
        assert_equal(s, u + u)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
