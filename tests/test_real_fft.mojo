"""Hermitian half spectra and reconstruction for even and odd lengths."""

from std.complex import ComplexFloat64 as C
from std.math import inf, nan, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import RealFFTPlan, FFTError as Failure
from fourier_model import samples, direct, close


def test_forward_and_inverse() raises:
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
        19,
        31,
        32,
        63,
        64,
        65,
        101,
        128,
        203,
        254,
    ]:
        var z = samples(n)
        var x: List[Float64] = [3]
        for j in range(n):
            x.append(z[j].re)
            z[j].im = 0
        x.append(7)
        var expected = direct(z)
        var h = n // 2
        comptime for w in [1, 2, 4, 8]:
            var p = RealFFTPlan[w](n)
            assert_equal(len(p), n)
            assert_equal(p.bins(), h + 1)
            var spec = p.forward(x[1 : n + 1])
            assert_equal(len(spec), h + 1)
            assert_equal(spec[0].im, 0.0)
            if n % 2 == 0:
                assert_equal(spec[h].im, 0.0)
            var buf = List[C](length=h + 3, fill=C(10))
            p.forward_into(x[1 : n + 1], buf[1 : h + 2])
            for i in range(h + 1):
                close(spec[i], expected[i], Float64(n))
                assert_equal(buf[1 + i], spec[i])
            assert_equal(buf[0], C(10))
            assert_equal(buf[h + 2], C(10))
            var y = p.inverse(spec)
            assert_equal(len(y), n)
            var dst = List[Float64](length=n + 2, fill=12)
            p.inverse_into(buf[1 : h + 2], dst[1 : n + 1])
            for i in range(n):
                close(C(y[i]), z[i])
                assert_equal(dst[i + 1], y[i])
            assert_equal(dst[0], 12.0)
            assert_equal(dst[n + 1], 12.0)


def test_inverse_arbitrary_spectrum() raises:
    for n in [1, 2, 3, 4, 6, 9, 16, 41, 98, 105, 206, 256]:
        var h = n // 2
        var z = samples(n, 8)
        z[0].im = 0
        if n % 2 == 0:
            z[h].im = 0
        for i in range(h + 1, n):
            z[i] = z[n - i].conj()
        var p = RealFFTPlan(n)
        var expected = direct[True](z)
        var y = p.inverse(z[: h + 1])
        for i in range(n):
            close(C(y[i]), expected[i])
        var restored = p.forward(y)
        for i in range(h + 1):
            close(restored[i], z[i])


def test_spectrum_checks() raises:
    with assert_raises(error=Failure.length):
        _ = RealFFTPlan(0)
    var odd = RealFFTPlan(7)
    var even = RealFFTPlan(6)
    var spec: List[C] = [C(1), C(2), C(3), C(0, 4)]
    _ = odd.inverse(spec)
    var target = List[Float64](length=6, fill=4)
    var old = target.copy()
    with assert_raises(error=Failure.spectrum):
        even.inverse_into(spec, target)
    spec[3] = C(0)
    spec[0] = C(1, bitcast[.float64](UInt64(1)))
    with assert_raises(error=Failure.spectrum):
        even.inverse_into(spec, target)
    spec[0] = C(1, -0.0)
    spec[2] = C(0, inf[.float64]())
    with assert_raises(error=Failure.nonfinite_input):
        even.inverse_into(spec, target)
    with assert_raises(error=Failure.length):
        even.inverse_into(spec[1:], target)
    with assert_raises(error=Failure.length):
        odd.inverse_into(spec, target)
    assert_equal(target, old)
    var before = List[C](length=4, fill=C(3))
    var dst = before.copy()
    target[5] = nan[.float64]()
    with assert_raises(error=Failure.nonfinite_input):
        even.forward_into(target, dst)
    with assert_raises(error=Failure.length):
        odd.forward_into(target, dst)
    with assert_raises(error=Failure.length):
        even.forward_into(target, dst[1:])
    assert_equal(dst, before)


def test_extreme_and_reuse() raises:
    for n in [3, 4, 6, 32, 101, 202, 4096, 4099]:
        var p = RealFFTPlan(n)
        var a = ldexp(Float64(1), Int32(1022))
        var x = List[Float64](length=n, fill=a)
        var orig = List[C](length=p.bins(), fill=C(1))
        var dst = orig.copy()
        if n >= 4:
            with assert_raises(error=Failure.overflow):
                p.forward_into(x, dst)
            assert_equal(dst, orig)
        var huge = List[C](length=p.bins(), fill=C(a))
        var y = p.inverse(huge)
        close(C(y[0]), C(a), a)
        for i in range(1, n):
            close(C(y[i]), C(0), a)
        var tiny = bitcast[.float64](UInt64(1))
        var impulse = List[Float64](length=n, fill=0)
        impulse[0] = tiny
        var bins = p.forward(impulse)
        for b in bins:
            assert_equal(b, C(tiny))
        assert_equal(p.inverse(bins), impulse)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
