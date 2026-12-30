"""Common error order, lane and tail checks for elliptic amplitudes."""

from std.collections import ImmSpan
from std.math import abs, inf, nan, nextafter, pi
from std.sys import simd_width_of
from std.testing import assert_equal, assert_raises, assert_true
from datastructures import (
    SpecialFunctionError as Failure,
    jacobi_zeta,
    jacobi_zeta_many,
    heuman_lambda,
    heuman_lambda_many,
)
from elliptic_model import near


def _scalar[heuman: Bool](k: Float64, p: Float64) raises Failure -> Float64:
    comptime if heuman:
        return heuman_lambda(k, p)
    else:
        return jacobi_zeta(k, p)


def _batch[
    heuman: Bool, w: Int
](k: ImmSpan[Float64, _], p: ImmSpan[Float64, _]) raises Failure -> List[
    Float64
]:
    comptime if heuman:
        return heuman_lambda_many[w](k, p)
    else:
        return jacobi_zeta_many[w](k, p)


def check_widths[heuman: Bool]() raises:
    var k: List[Float64] = [
        0,
        0,
        0.8,
        1,
        -1,
        0.125,
        0.75,
        nextafter(Float64(1), 0),
        1e-8,
        1e-155,
        0.9,
        0.5,
        -0.5,
        0.75,
        1e-9,
        1,
        1e-40,
        0.5,
        0.9,
    ]
    var p: List[Float64] = [
        0,
        0.5,
        -5,
        -pi / 2,
        1.6,
        pi,
        -0.0,
        nextafter(Float64(pi / 2), 2),
        1e99,
        0.5,
        1e-308,
        -1.7,
        -0.625,
        1e280,
        2.25,
        Float64.max_finite,
        2.75,
        5.5,
        1e-160,
    ]
    comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
        for n in range(len(k)):
            var x = ImmSpan(k)[1 : n + 1]
            var y = ImmSpan(p)[1 : n + 1]
            var z = _batch[heuman, w](x, y)
            assert_equal(len(z), n)
            for i in range(n):
                near(z[i], _scalar[heuman](x[i], y[i]))
                comptime if not heuman:
                    assert_true(abs(z[i]) <= 1)


def check_failures[heuman: Bool]() raises:
    var k = List[Float64](length=13, fill=0.5)
    var p = k.copy()
    p[12] = nan[.float64]()
    with assert_raises(error=Failure.domain(0)):
        _ = _scalar[heuman](nextafter(Float64(1), 2), 0)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = _scalar[heuman](-2, bad)
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = _scalar[heuman](bad, 0)
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=Failure.length_mismatch()):
            _ = _batch[heuman, w](ImmSpan(k)[1:], p)
        for i in range(12):
            k[i] = -1.1
            with assert_raises(error=Failure.domain(i)):
                _ = _batch[heuman, w](k, p)
            k[i] = 0
        with assert_raises(error=Failure.nonfinite_argument(12)):
            _ = _batch[heuman, w](k, p)
