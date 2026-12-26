"""Owen's T by a transformed integral, closed forms and symmetry."""
from std.math import (
    abs,
    atan,
    exp,
    inf,
    isfinite,
    nan,
    nextafter,
    pi,
    sqrt,
    tan,
)
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    owens_t,
    owens_t_many,
    NormalDistribution,
    SpecialFunctionError,
)


def _relative(value: Float64, expected: Float64, tol: Float64 = 3e-13) raises:
    assert_true(
        isfinite(value)
        and abs(value - expected) <= tol * abs(expected) + Float64(1e-323),
        String(value, " versus ", expected),
    )


def _angle(h: Float64, a: Float64) -> Float64:
    # t=tan(theta) cancels the denominator. Composite Simpson's
    # rule on a uniform angle grid has no slope reduction.
    comptime n = 8192
    var d = atan(a) / Float64(n)
    var area = Float64(0)
    var carry = Float64(0)
    for i in range(n + 1):
        var t = tan(Float64(i) * d)
        var v = exp(-0.5 * h * h * (1 + t * t))
        var weight = Float64(1 if i == 0 or i == n else 2 if i % 2 == 0 else 4)
        var add = weight * v - carry
        var total = area + add
        carry = (total - area) - add
        area = total
    return d * area / (6 * pi)


def test_symmetries_and_axes() raises:
    assert_equal(owens_t(1, 0), 0.0)
    assert_equal(
        bitcast[.uint64](owens_t(1, -0.0)), bitcast[.uint64](Float64(-0.0))
    )
    for i in range(-65, 66):
        var x = Float64(i) / 8
        _relative(owens_t(0, x), atan(x) / (2 * pi))
        for a in [Float64(0.125), Float64(1), Float64(1.5), Float64(80)]:
            var v = owens_t(x, a)
            assert_equal(owens_t(-x, a), v)
            assert_equal(owens_t(x, -a), -v)
            assert_true(v >= 0 and v <= 0.25)
    _relative(owens_t(1, 1e-300), 1e-300 * exp(Float64(-0.5)) / (2 * pi))


def test_normal_identity_and_underflow() raises:
    var normal = NormalDistribution()
    for x in [
        Float64(0),
        Float64(0.5),
        Float64(1),
        Float64(3),
        Float64(5),
        Float64(9),
        Float64(15),
        Float64(27),
        Float64(37.5),
        Float64(38),
        Float64(38.4),
        Float64(39),
        Float64.max_finite,
    ]:
        var q = normal.survival(x)
        _relative(owens_t(x, 1), 0.5 * q * (1 - q))
        _relative(owens_t(x, Float64.max_finite), 0.5 * q)
    assert_true(owens_t(38, 0.05) > 0)
    assert_equal(owens_t(Float64.max_finite, Float64.max_finite), 0.0)


def test_angle_integration_and_monotonicity() raises:
    for x in [
        Float64(0.125),
        Float64(0.5),
        Float64(1.25),
        Float64(3),
        Float64(7),
        Float64(12),
    ]:
        var last = Float64(0)
        for a in [
            Float64(0.015625),
            Float64(0.375),
            Float64(0.75),
            Float64(1),
            Float64(1.5),
            Float64(3),
            Float64(8),
        ]:
            var y = owens_t(x, a)
            _relative(y, _angle(x, a), 3e-12)
            assert_true(
                y + 1e-14 * last >= last, String(x, " ", a, " ", last, " ", y)
            )
            last = y


def test_mixed_groups() raises:
    var h: List[Float64] = [nan[.float64]()]
    var a: List[Float64] = [inf[.float64]()]
    for n in range(34):
        comptime for w in [1, 2, 4, 8]:
            var batch = owens_t_many[w](h[1:], a[1:])
            assert_equal(len(batch), n)
            for i in range(n):
                _relative(batch[i], owens_t(h[i + 1], a[i + 1]))
        h.append(
            Float64(31 * n % 81 - 40) if n % 3 == 0 else Float64(n % 7) / 8
        )
        a.append(Float64(53 * n % 97 - 48) / 16)


def test_failures() raises:
    for v in [inf[.float64](), nan[.float64](), -inf[.float64]()]:
        with assert_raises():
            _ = owens_t(v, 0)
        with assert_raises():
            _ = owens_t(0, v)
    var x: List[Float64] = [0, 1, 2, 3, 4, 5, inf[.float64]()]
    var y: List[Float64] = [1, 2, 3, 4, 5, nan[.float64](), 0]
    with assert_raises():
        _ = owens_t_many[4](x, y[:6])
    var caught = False
    try:
        _ = owens_t_many[4](x, y)
    except e:
        assert_equal(e, SpecialFunctionError.nonfinite_argument(5))
        caught = True
    assert_true(caught)


def test_small_slope_switch_and_mixed_lanes() raises:
    for h in [Float64(0.125), Float64(1), Float64(7), Float64(35)]:
        var b = Float64(1e-8) / max(h, Float64(1))
        var a: List[Float64] = [
            nextafter(b, Float64(0)),
            b,
            nextafter(b, Float64(1)),
            -b,
            1,
            0.25,
            b,
            5e-324,
            b * 0.125,
        ]
        var heights = List[Float64](length=len(a), fill=h)
        comptime for w in [1, 2, 4, 8]:
            var z = owens_t_many[w](heights, a)
            for i in range(len(a)):
                if abs(a[i]) <= b * 2:
                    _relative(
                        z[i],
                        exp(-0.5 * h * h) * (a[i] / (2 * Float64(pi))),
                        2e-15,
                    )
                _relative(z[i], owens_t(h, a[i]), 2e-15)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
