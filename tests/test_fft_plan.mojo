"""Public Fourier plans at composite, prime and dyadic lengths."""

from std.complex import ComplexFloat64 as C
from std.math import abs, inf, nan, ldexp, cos, sin, pi
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import FFTPlan, FFTError as Failure
from fourier_model import samples, direct, close


def test_direct_all_modes() raises:
    for n in [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        12,
        15,
        16,
        17,
        25,
        31,
        32,
        63,
        64,
        65,
        101,
        128,
        137,
        255,
    ]:
        var v = samples(n + 2)
        var expected = direct(v[1 : n + 1])
        comptime for w in [1, 2, 4, 8]:
            var p = FFTPlan[w](n)
            assert_equal(len(p), n)
            var y = p.forward(v[1 : n + 1])
            assert_equal(len(y), n)
            var data = v.copy()
            p.forward_inplace(data[1 : n + 1])
            var target = samples(n + 2, 1)
            var before = target.copy()
            p.forward_into(v[1 : n + 1], target[1 : n + 1])
            for i in range(n):
                close(y[i], expected[i], Float64(n))
                assert_equal(y[i], data[i + 1])
                assert_equal(y[i], target[i + 1])
            for i in [0, n + 1]:
                assert_equal(target[i], before[i])
                assert_equal(data[i], v[i])
        assert_equal(v, samples(n + 2))


def test_reuse_and_parseval() raises:
    for n in [1, 7, 8, 81, 256, 257, 1000, 4096, 4099]:
        var p = FFTPlan[8](n)
        for j in range(5):
            var x = samples(n, j)
            var y = p.forward(x)
            var a: Float64 = 0
            var b: Float64 = 0
            for i in range(n):
                a += x[i].squared_norm()
                b += y[i].squared_norm()
            assert_true(abs(b - Float64(n) * a) <= 3e-12 * b)
            var zero = List[C](length=n, fill=C(0))
            p.forward_inplace(zero)
            for value in zero:
                assert_equal(value, C(0))


def test_extreme_magnitudes() raises:
    var small = bitcast[.float64](UInt64(1))
    var large = ldexp(Float64(1), Int32(1022))
    for n in [1, 2, 3, 4, 7, 129]:
        var p = FFTPlan(n)
        var x = List[C](length=n, fill=C(0))
        x[0] = C(large, -large)
        var a = p.forward(x)
        x[0] = C(small, -small)
        var b = p.forward(x)
        for i in range(n):
            close(a[i], C(large, -large), large)
            assert_equal(b[i], C(small, -small))


def test_validation_and_atomic_outputs() raises:
    for n in [-1, 0, (1 << 53) + 1, Int.max]:
        with assert_raises(error=Failure.length):
            _ = FFTPlan(n)
    var p = FFTPlan(7)
    var x = samples(8)
    var target = samples(7)
    var old = target.copy()
    with assert_raises(error=Failure.length):
        _ = p.forward(x)
    with assert_raises(error=Failure.length):
        p.forward_into(x[:7], target[1:])
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        x[6] = C(1, bad)
        with assert_raises(error=Failure.nonfinite_input):
            p.forward_into(x[:7], target)
        assert_equal(target, old)
    var big = List[C](length=7, fill=C(1e308))
    var previous = big.copy()
    with assert_raises(error=Failure.overflow):
        p.forward_inplace(big)
    assert_equal(big, previous)
    p.forward_into(old, target)
    assert_equal(target, p.forward(old))


def test_spectrum_order_across_padded_lengths() raises:
    for n in [255, 257, 500, 1000, 1024, 1025, 4093, 8192]:
        var x = samples(n)
        var scalar = FFTPlan[1](n)
        var expected = scalar.forward(x)
        comptime for w in [2, 4, 8]:
            var p = FFTPlan[w](n)
            var y = p.forward(x)
            for i in range(n):
                close(y[i], expected[i], Float64(n))
            var impulse = List[C](length=n, fill=C(0))
            impulse[n - 1] = C(1)
            p.forward_inplace(impulse)
            # Shifting by n-1 increases the phase by one turn over n bins.
            for k in range(n):
                var t = 2 * Float64(pi) * Float64(k) / Float64(n)
                close(impulse[k], C(cos(t), sin(t)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
