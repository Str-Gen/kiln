"""Positive-sign inverse, including scaled inputs and disjoint outputs."""

from std.complex import ComplexFloat64 as C
from std.math import inf, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import FFTError as Failure, FFTPlan
from fourier_model import samples, direct, close


def test_inverse_direct_and_conjugate_identity() raises:
    for n in [
        1,
        2,
        3,
        4,
        5,
        7,
        8,
        11,
        12,
        16,
        30,
        31,
        32,
        63,
        64,
        65,
        101,
        128,
        203,
    ]:
        var v = samples(n + 2, 7)
        var expected = direct[True](v[1 : n + 1])
        comptime for w in [1, 2, 4, 8]:
            var p = FFTPlan[w](n)
            var y = p.inverse(v[1 : n + 1])
            assert_equal(len(y), n)
            var target = samples(n + 2, 19)
            var original = target.copy()
            p.inverse_into(v[1 : n + 1], target[1 : n + 1])
            var a = v.copy()
            p.inverse_inplace(a[1 : n + 1])
            var z = p.forward(v[1 : n + 1])
            for i in range(n):
                close(y[i], expected[i])
                close(y[i], z[(n - i) % n] * (1 / Float64(n)))
                assert_equal(target[i + 1], y[i])
                assert_equal(a[i + 1], y[i])
            for j in [0, n + 1]:
                assert_equal(target[j], original[j])
                assert_equal(a[j], v[j])
        assert_equal(v, samples(n + 2, 7))


def test_round_trip() raises:
    for n in [1, 3, 4, 47, 63, 256, 257, 513, 997, 4096, 4099]:
        var x = samples(n)
        comptime for w in [1, 2, 4, 8]:
            var p = FFTPlan[w](n)
            var y = p.forward(x)
            p.inverse_inplace(y)
            var z = p.inverse(x)
            p.forward_inplace(z)
            for i in range(n):
                close(y[i], x[i])
                close(z[i], x[i])


def test_normalized_before_overflow_and_underflow() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var huge = ldexp(Float64(1), Int32(1023))
    for n in [1, 3, 8, 97, 128]:
        var p = FFTPlan(n)
        var v = List[C](length=n, fill=C(huge, -huge))
        p.inverse_inplace(v)
        close(v[0], C(huge, -huge), huge)
        var w = List[C](length=n, fill=C(-tiny, tiny))
        p.inverse_inplace(w)
        assert_equal(w[0], C(-tiny, tiny))
        for k in range(1, n):
            close(v[k], C(0), huge)
            assert_equal(w[k], C(0))


def test_inverse_recovery() raises:
    var p = FFTPlan(8)
    var x = samples(8)
    var y = samples(8, 9)
    var old = y.copy()
    with assert_raises(error=Failure.length):
        _ = p.inverse(x[1:])
    with assert_raises(error=Failure.length):
        p.inverse_into(x, y[:7])
    x[7] = C(inf[.float64]())
    with assert_raises(error=Failure.nonfinite_input):
        p.inverse_into(x, y)
    assert_equal(y, old)
    # Choose quadrant signs to make a component of bin one exceed
    # binary64 even after normalization.
    var a: Float64 = 1.7e308
    var u: List[C] = [
        C(a),
        C(a, -a),
        C(0, -a),
        C(-a, -a),
        C(-a),
        C(-a, a),
        C(0, a),
        C(a, a),
    ]
    var before = u.copy()
    with assert_raises(error=Failure.overflow):
        p.inverse_inplace(u)
    assert_equal(u, before)
    p.inverse_into(old, y)
    assert_equal(y, p.inverse(old))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
