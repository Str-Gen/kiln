"""One-sided Parseval weights for every parity and transform route."""

from std.math import abs, inf, nan, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import RealFFTPlan, energy_spectrum, FFTError as Failure
from fourier_model import samples, direct
from signal_product_model import check


def test_independent_spectra() raises:
    for n in [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        11,
        15,
        16,
        17,
        31,
        32,
        63,
        64,
        65,
        101,
        128,
        203,
        254,
        257,
    ]:
        var z = samples(n, 9)
        var x: List[Float64] = [9]
        for j in range(n):
            x.append(z[j].re)
            z[j].im = 0
        var full = direct(z)
        var want = List[Float64](length=n // 2 + 1, fill=0)
        for k in range(n):
            want[min(k, n - k)] += full[k].squared_norm() / Float64(n)
        comptime for w in [1, 2, 4, 8]:
            var p = RealFFTPlan[w](n)
            var y = p.energy(x[1:])
            assert_equal(len(y), p.bins())
            check(energy_spectrum[w](x[1:]), want)
            var dst = List[Float64](length=p.bins() + 2, fill=7)
            p.energy_into(x[1:], dst[1 : 1 + p.bins()])
            assert_equal(dst[0], 7.0)
            assert_equal(dst[1 + p.bins()], 7.0)
            check(dst[1 : 1 + p.bins()], want)
            var bins = p.forward(x[1:])
            check(p.inverse(bins), x[1:])
            check(y, want)


def test_energy_conservation_and_endpoints() raises:
    for n in [2, 3, 257, 1000, 4096, 4099]:
        var x = List[Float64](length=n, fill=0)
        var sum: Float64 = 0
        for j in range(n):
            x[j] = Float64(j % 41 - 20) / 64
            sum += x[j] * x[j]
        var total: Float64 = 0
        for value in energy_spectrum(x):
            assert_true(value >= 0)
            total += value
        assert_true(abs(total - sum) < sum * 1e-12)
    var a: List[Float64] = [1, -1, 1, -1]
    var expected: List[Float64] = [0, 0, 4]
    check(energy_spectrum(a), expected)
    var odd: List[Float64] = [1, 0, 0, 0, 0]
    var weights: List[Float64] = [0.2, 0.4, 0.4]
    check(energy_spectrum(odd), weights)


def test_scaling() raises:
    var big = ldexp(Float64(1), Int32(510))
    var x = List[Float64](length=8, fill=big)
    var y = energy_spectrum(x)
    assert_equal(y[0], ldexp(Float64(1), Int32(1023)))
    for i in range(1, len(y)):
        assert_equal(y[i], 0.0)
    var z: List[Float64] = [ldexp(Float64(1), Int32(-537))]
    assert_equal(energy_spectrum(z)[0], bitcast[.float64](UInt64(1)))


def test_checked_output() raises:
    var p = RealFFTPlan(4)
    var x: List[Float64] = [1, 1, 1, 1]
    var empty = List[Float64]()
    assert_equal(energy_spectrum(empty), empty)
    var dst: List[Float64] = [3, 4, 5]
    var saved = dst.copy()
    with assert_raises(error=Failure.length):
        p.energy_into(x[1:], dst)
    with assert_raises(error=Failure.length):
        p.energy_into(x, dst[:2])
    var bad: List[Float64] = [1e200, -1e200, 1e200, -1e200]
    with assert_raises(error=Failure.overflow):
        p.energy_into(bad, dst)
    for v in [inf[.float64](), nan[.float64]()]:
        bad[3] = v
        with assert_raises(error=Failure.nonfinite_input):
            p.energy_into(bad, dst)
    assert_equal(dst, saved)
    p.energy_into(x, dst)
    var want: List[Float64] = [4, 0, 0]
    check(dst, want)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
