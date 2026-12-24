"""Normalized complex spherical harmonics with signed orders."""

from std.complex import ComplexFloat64
from std.math import abs, cos, sin, sqrt, inf, nan
from std.math import pi, acos, isfinite
from orthogonal_model import near
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    spherical_harmonic,
    spherical_harmonic_many,
    gauss_legendre,
    legendre_p,
    SpecialFunctionError,
)


def test_phase() raises:
    var y = spherical_harmonic(0, 0, 1.0, -2.0)
    assert_true(abs(y.re - 1 / sqrt(4 * Float64(pi))) < 1e-15)
    assert_equal(y.im, 0)
    for m in [-1, 1]:
        var v = spherical_harmonic(1, m, 0.5, 0.25)
        var a = sqrt(3 / (8 * Float64(pi))) * sin(Float64(0.5))
        assert_true(abs(v.re + Float64(m) * a * cos(Float64(0.25))) < 1e-15)
        assert_true(abs(v.im + a * sin(Float64(0.25))) < 1e-15)


def test_legendre_scaling_and_signed_symmetries() raises:
    for n in range(10):
        for m in range(n + 1):
            var ratio = Float64(2 * n + 1) / (4 * Float64(pi))
            for j in range(n - m + 1, n + m + 1):
                ratio /= Float64(j)
            for i in range(-13, 15):
                var a = Float64(i) * 0.27
                var b = -Float64(i) * 0.11
                var y = spherical_harmonic(n, m, a, b)
                var scalar = legendre_p(n, m, cos(a)) * sqrt(ratio)
                if sin(a) < 0 and m % 2:
                    scalar = -scalar
                near(y.re, scalar * cos(Float64(m) * b))
                near(y.im, scalar * sin(Float64(m) * b))
                var neg = spherical_harmonic(n, -m, a, b)
                assert_equal(neg.re, -y.re if m % 2 else y.re)
                assert_equal(neg.im, y.im if m % 2 else -y.im)
                var back = spherical_harmonic(n, m, -a, b + Float64(pi))
                near(back.re, y.re)
                near(back.im, y.im)


def test_gaussian_products() raises:
    for m in [0, 1, 2, 5]:
        for n in range(m, 8):
            for k in range(m, n + 1):

                def product(x: Float64) {m, n, k} -> Float64:
                    try:
                        var theta = acos(x)
                        var y = spherical_harmonic(n, m, theta, 0)
                        var z = spherical_harmonic(k, m, theta, 0)
                        return y.re * z.re
                    except:
                        return nan[.float64]()

                near(
                    2 * Float64(pi) * gauss_legendre[16](product, -1, 1),
                    Float64(k == n),
                )


def test_addition_norm_and_underflow_repair() raises:
    for n in [0, 1, 7, 32, 63, 128, 255, 512]:
        for theta in [
            0.0,
            1e-8,
            0.27,
            0.5,
            1.5707963267948966,
            -2.62,
            3.141592653589793,
        ]:
            var norm = Float64(0)
            for m in range(n + 1):
                var y = spherical_harmonic(n, m, theta, 2.1)
                norm += (y.re * y.re + y.im * y.im) * Float64(
                    1 if m == 0 else 2
                )
            near(norm, Float64(2 * n + 1) / (4 * Float64(pi)), 4e-13)
    # The normalized diagonal underflows. The requested degree
    # can still be in the oscillatory region.
    var value = spherical_harmonic(2600, 700, 0.3, 1.25)
    assert_true(isfinite(value.re) and abs(value.re) > 1e-5)
    assert_true(isfinite(value.im) and abs(value.im) > 1e-5)
    # Binary64 inputs evaluated in the 113-bit reference.
    near(value.re, -0.051008642780024052, 2e-12)
    near(value.im, 0.76654081184064693, 2e-12)
    var west = spherical_harmonic(2600, -700, 0.3, 1.25)
    assert_equal(value.re, west.re)
    assert_equal(value.im, -west.im)


def test_large_phase_and_nonfinite() raises:
    var pi_ = Float64(pi)
    var angles: List[Float64] = [
        0,
        pi_,
        pi_ / 2,
        -pi_ / 4,
        1e240,
        -1e-11,
        1.1,
        0.25,
        1.25,
    ]
    var az: List[Float64] = [
        0,
        1,
        Float64.max_finite,
        1.11e25,
        -1.23e270,
        1.2e100,
        19,
        10.5,
        0.258,
    ]
    for m in [-7, -2, 0, 1, 2, 7]:
        comptime for w in [1, 2, 4, 8]:
            var list = spherical_harmonic_many[w](9, m, angles, az)
            for i in range(len(az)):
                var r = spherical_harmonic(9, m, angles[i], 0)
                var base = ComplexFloat64(cos(az[i]), sin(az[i]))
                var phase = ComplexFloat64(1)
                for _ in range(abs(m)):
                    phase *= base
                near(list[i].re, r.re * phase.re)
                near(list[i].im, r.re * phase.im * Float64(-1 if m < 0 else 1))
    az[6] = nan[.float64]()
    angles[7] = inf[.float64]()
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(6)):
            _ = spherical_harmonic_many[w](2, -1, angles, az)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(6)):
            _ = spherical_harmonic_many[w](2, 3, angles, az)
        with assert_raises(error=SpecialFunctionError.length_mismatch()):
            _ = spherical_harmonic_many[w](2, 1, angles, az[1:])
        assert_equal(
            len(spherical_harmonic_many[w](2, -1, angles[:0], az[:0])), 0
        )
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = spherical_harmonic(-1, 0, 0, 0)
    assert_equal(spherical_harmonic(2, Int.min, 0, 0).re, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
