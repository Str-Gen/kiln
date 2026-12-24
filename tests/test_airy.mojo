"""Airy equations, origin limits, oscillatory and decaying tails."""

from std.math import cos, pi, nan, sin, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    airy_ai,
    airy_bi,
    airy_ai_prime,
    airy_bi_prime,
    airy_ai_many,
    airy_bi_many,
    airy_ai_prime_many,
    airy_bi_prime_many,
    SpecialFunctionError,
)
from wave_model import near


def _series(x: Float64, y: Float64, dy: Float64) -> Tuple[Float64, Float64]:
    # The ODE fixes coefficient k+2 from k-1.
    var a = List[Float64](length=70, fill=0)
    a[0] = y
    a[1] = dy
    for i in range(3, len(a)):
        a[i] = a[i - 3] / Float64(i * (i - 1))
    var f = Float64(0)
    var d = Float64(0)
    for i in range(len(a) - 1, -1, -1):
        d = d * x + f
        f = f * x + a[i]
    return f, d


def test_series() raises:
    for i in range(-48, 49):
        var x = Float64(i) / 16
        var (a, ap) = _series(
            x, 0.3550280538878172392601, -0.2588194037928067984052
        )
        var (b, bp) = _series(
            x, 0.6149266274460007351509, 0.4482883573538263579148
        )
        near(airy_ai(x), a, 1)
        near(airy_bi(x), b, 1)
        near(airy_ai_prime(x), ap, 1)
        near(airy_bi_prime(x), bp, 1)


def test_wronskian_and_tails() raises:
    for x in [
        -1e8,
        -10000.25,
        -90.0,
        -50.5,
        -12.0,
        -6.25,
        -3.0,
        -1.0,
        0.0,
        1.0,
        2.0,
        4.0,
        8.0,
        21.0,
        44.5,
        91.0,
        104.0,
    ]:
        var a = airy_ai(x)
        var b = airy_bi(x)
        var ap = airy_ai_prime(x)
        var bp = airy_bi_prime(x)
        near(a * bp - ap * b, 1 / Float64(pi))
    assert_equal(airy_ai(150), 0)
    assert_equal(airy_ai_prime(150), 0)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = airy_bi(150)


def test_zeros_and_values() raises:
    near(airy_ai(-2.33810741045976703849), 0, 1, 1e-14)
    near(airy_bi(-1.17371322270912792492), 0, 1, 1e-14)
    near(airy_ai_prime(-1.01879297164747108902), 0, 1, 1e-14)
    near(airy_bi_prime(-2.29443968261412324662), 0, 1, 1e-14)
    near(airy_ai(10), 1.1047532552898686e-10)
    near(airy_bi(10), 455641153.54822514)


def test_batches_and_errors() raises:
    var data: List[Float64] = [
        0,
        -1000000.25,
        -35,
        -6,
        -2.5,
        -1,
        -0.001,
        0,
        1,
        2.5,
        3.25,
        4,
        43,
        100,
    ]
    var x = data[1:]
    comptime for w in [1, 2, 4, 8]:
        var a = airy_ai_many[w](x)
        var b = airy_bi_many[w](x)
        var ap = airy_ai_prime_many[w](x)
        var bp = airy_bi_prime_many[w](x)
        for i in range(len(x)):
            near(a[i], airy_ai(x[i]))
            near(b[i], airy_bi(x[i]))
            near(ap[i], airy_ai_prime(x[i]))
            near(bp[i], airy_bi_prime(x[i]))
        assert_equal(len(airy_bi_many[w](x[:0])), 0)
    data[8] = 111
    data[9] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.overflow(7)):
        _ = airy_bi_prime_many[4](data[1:])
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(8)):
        _ = airy_ai_many[4](data[1:])


def test_extreme_phase_and_boundary() raises:
    # At 2^36 the exact phase is an even integer plus 2/3+pi/4.
    # This decomposition is independent of the wide phase reducer.
    var a = Float64(12009599006321322)
    var b = Float64(2 / 3) + Float64(pi) / 4
    var u = sin(a) * cos(b) + cos(a) * sin(b)
    var v = cos(a) * cos(b) - sin(a) * sin(b)
    var scale = 1 / sqrt(Float64(pi))
    near(airy_ai(-68719476736), u * scale / 512, 1 / Float64(512))
    near(airy_bi(-68719476736), v * scale / 512, 1 / Float64(512))
    near(airy_ai_prime(-68719476736), -v * scale * 512, 512)
    near(airy_bi_prime(-68719476736), u * scale * 512, 512)
    # Leading sin/cos amplitudes evaluated with 560 decimal digits.
    var x: List[Float64] = [-1e50, -1e200, -Float64.max_finite]
    var y = airy_ai_many[2](x)
    near(y[0], 2.796604935762015e-14)
    near(y[1], 5.555442174795448e-51)
    near(y[2], 3.0353500131323018e-78)
    near(airy_bi(x[2]), -3.8114677212932573e-78)
    near(airy_ai_prime(x[2]), 5.110342713827598e76)
    near(airy_bi_prime(x[2]), 4.069738997622664e76)
    near(airy_bi(104.43620384480954), Float64.max_finite)
    near(airy_bi_prime(104.20871750754523), Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = airy_bi(104.43620384480955)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = airy_bi_prime(104.20871750754524)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
