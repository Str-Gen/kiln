"""Independent branch equations, representable neighbors and SIMD order."""

from std.math import abs, exp, inf, isfinite, ldexp, log, nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    lambert_w0,
    lambert_wm1,
    lambert_w0_many,
    lambert_wm1_many,
    SpecialFunctionError,
)


def _near(a: Float64, b: Float64, tol: Float64 = 6e-15) raises:
    assert_true(
        isfinite(a) and abs(a - b) <= tol * abs(b) + Float64(5e-324),
        String(a, " vs ", b),
    )


def test_endpoint_and_neighbors() raises:
    var cut = Float64(-0.36787944117144233)
    assert_equal(lambert_w0(cut), Float64(-1))
    assert_equal(lambert_wm1(cut), Float64(-1))
    # Solve w exp(w)=x with 90-digit decimals, starting from
    # -1 +/- sqrt(2(1+e*x)) at each of the first five exact dyadics.
    var p: List[Float64] = [
        -0.9999999846957459,
        -0.9999999768481082,
        -0.9999999710552251,
        -0.9999999662421877,
        -0.9999999620344922,
    ]
    var q: List[Float64] = [
        -1.0000000153042543,
        -1.0000000231518922,
        -1.0000000289447755,
        -1.000000033757813,
        -1.000000037965509,
    ]
    var x = cut
    for i in range(len(p)):
        x = nextafter(x, Float64(0))
        _near(lambert_w0(x), p[i], 3e-16)
        _near(lambert_wm1(x), q[i], 3e-16)
    var bad = nextafter(cut, Float64(-1))
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = lambert_w0(bad)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = lambert_wm1(bad)


def test_known_roots_and_subnormals() raises:
    assert_equal(bitcast[.uint64, 1](lambert_w0(-0.0)), UInt64(1) << 63)
    assert_equal(lambert_w0(0), Float64(0))
    assert_equal(lambert_w0(5e-324), Float64(5e-324))
    assert_equal(lambert_w0(-5e-324), Float64(-5e-324))
    _near(lambert_w0(1), 0.567143290409783873)
    _near(lambert_w0(Float64.max_finite), 703.2270331047702)
    _near(lambert_w0(1e300), 684.2472086297608)
    _near(lambert_wm1(-5e-324), -751.0615595398791)
    _near(lambert_wm1(-1e-300), -697.3227762954601)
    _near(lambert_wm1(-0.125), -3.2616856845764888)
    for k in range(-63, 257):
        var w = Float64(k) / 64
        _near(lambert_w0(w * exp(w)), w, 4e-14)
    for k in range(65, 1024):
        var w = -Float64(k) / 64
        _near(lambert_wm1(w * exp(w)), w, 4e-14)


def test_defining_equation_and_order() raises:
    var a = Float64(-1)
    var b = Float64(-1)
    for k in range(4095, 0, -1):
        var x = Float64(k) * (-0.36787944117144233 / 4096)
        var y = lambert_w0(x)
        var z = lambert_wm1(x)
        assert_true(y > a and z < b)
        _near(y * exp(y), x)
        _near(z * exp(z), x)
        a = y
        b = z
    var prev = Float64(0)
    for k in range(-1074, 1024):
        var x = ldexp(Float64(1), Int32(max(k, -1022)))
        if k < -1022:
            x *= ldexp(Float64(1), Int32(k + 1022))
        var y = lambert_w0(x)
        assert_true(y > prev)
        if x > 1:
            _near(y + log(y), log(x))
        else:
            _near(y * exp(y), x)
        if k <= -2:
            var z = lambert_wm1(-x)
            _near(z + log(-z), log(x))
        prev = y


def test_mixed_groups_and_tails() raises:
    var vals: List[Float64] = [
        -99,
        -0.36787944117144233,
        -0.3678794411714423,
        -5e-324,
        -0.15,
        -1e-50,
        -0.25,
        -0.3125,
        -0.35,
        -0.01,
        -0.1,
        0,
        1e-308,
        1,
        1e300,
        Float64.max_finite,
        2,
        7,
    ]
    comptime for w in [1, 2, 4, 8]:
        for i in range(1, len(vals) + 1):
            var x = lambert_w0_many[w](vals[1:i])
            assert_equal(len(x), i - 1)
            for k in range(len(x)):
                _near(x[k], lambert_w0(vals[k + 1]))
            if i <= 11:
                var y = lambert_wm1_many[w](vals[1:i])
                assert_equal(len(y), i - 1)
                for k in range(len(y)):
                    _near(y[k], lambert_wm1(vals[k + 1]))


def test_first_error() raises:
    var values: List[Float64] = [
        -0.2,
        -0.1,
        -0.3,
        -1e-300,
        -0.125,
        0,
        -1,
        inf[.float64](),
        nan[.float64](),
    ]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.pole(5)):
            _ = lambert_wm1_many[w](values)
        with assert_raises(error=SpecialFunctionError.domain(6)):
            _ = lambert_w0_many[w](values)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = lambert_wm1_many[w](values[7:])
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = lambert_wm1(5e-324)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = lambert_wm1(-0.0)
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = lambert_w0(nan[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
