"""Chebyshev coefficients checked against the direct cosine transform."""

from std.collections import ImmSpan
from std.math import abs, cos, sin, exp, inf, nan
from std.math import pi
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    chebyshev_interpolate,
    chebyshev_approximate,
    ChebyshevSeries,
    SIMDRealFunction,
    SpecialFunctionError,
)


def _quadratic(x: Float64) -> Float64:
    return x * x + 1


def test_polynomial_reconstruction() raises:
    var f = chebyshev_approximate(_quadratic, -2, 2)
    assert_equal(len(f.coefficients()), 3)
    assert_true(abs(f.coefficients()[0] - 6) < 1e-14)
    assert_true(abs(f.coefficients()[2] - 2) < 1e-14)
    var d = f.derivative()
    for i in range(129):
        var x = Float64(i - 64) / 32
        assert_true(abs(f.value(x) - _quadratic(x)) < 1e-14)
        assert_true(abs(d.value(x) - 2 * x) < 1e-14)


@fieldwise_init
struct _Wave(SIMDRealFunction):
    var omega: Float64

    def evaluate[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return cos(self.omega * x) + sin(x) * 0.25


def _direct(n: Int) -> List[Float64]:
    var outp = List[Float64]()
    for k in range(n):
        var sum = Float64(0)
        for j in range(n):
            var theta = (Float64(j) + 0.5) * Float64(pi) / Float64(n)
            var x = cos(theta) * 1.5 + 0.5
            sum += (cos(7 * x) + sin(x) * 0.25) * cos(theta * Float64(k))
        outp.append(2 * sum / Float64(n))
    return outp^


def test_direct_cosine_transform_odd_even_and_singleton() raises:
    for n in range(1, 72):
        var refc = _direct(n)
        comptime for w in [1, 2, 4, 8]:
            var interp = chebyshev_interpolate[w](_Wave(7), n, -1, 2)
            var got = interp.coefficients()
            assert_equal(len(got), n)
            for k in range(n):
                assert_true(abs(got[k] - refc[k]) < 5e-14)
            for j in range(n):
                var x = (
                    cos((Float64(j) + 0.5) * Float64(pi) / Float64(n)) * 1.5
                    + 0.5
                )
                assert_true(
                    abs(interp.value(x) - _Wave(7).evaluate[1](x)) < 7e-14
                )


def _zero(x: Float64) -> Float64:
    return x * 0


def _step(x: Float64) -> Float64:
    return 1 if x >= 0 else -1


def test_adaptive_tail_stop_and_budget() raises:
    var zero = chebyshev_approximate(_zero)
    assert_equal(len(zero.coefficients()), 0)
    assert_equal(zero.value(0.5), 0)
    with assert_raises(error=SpecialFunctionError.convergence_failure(0)):
        _ = chebyshev_approximate(_step, max_refinements=2)
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.convergence_failure(0)):
            _ = chebyshev_approximate[w](_Wave(318), max_refinements=1)
        var s = chebyshev_approximate[w](
            _Wave(318), max_refinements=3, tolerance=1e-12
        )
        assert_true(256 < len(s.coefficients()) and len(s.coefficients()) < 512)
        for j in range(200):
            var x = Float64(j - 100) / 100
            assert_true(abs(s.value(x) - _Wave(318).evaluate[1](x)) < 1e-11)


def test_sampling_order_and_bad_arguments() raises:
    var seen = List[Float64]()

    def note(x: Float64) {mut seen} -> Float64:
        seen.append(x)
        return x

    _ = chebyshev_interpolate(note, 19)
    assert_equal(len(seen), 19)
    for i in range(1, len(seen)):
        assert_true(seen[i] < seen[i - 1])
    assert_equal(seen[9], 0)

    def bad(x: Float64) -> Float64:
        return x if x > 0 else nan[.float64]()

    with assert_raises(error=SpecialFunctionError.nonfinite_argument(4)):
        _ = chebyshev_interpolate(bad, 9)
    for n in [-1, 0, 16777217]:
        with assert_raises(error=SpecialFunctionError.domain(0)):
            _ = chebyshev_interpolate(note, n)
    for r in [-1, 0, 17]:
        with assert_raises(error=SpecialFunctionError.domain(0)):
            _ = chebyshev_approximate(note, max_refinements=r)
    for tol in [-1.0, 0.0, 1.0]:
        with assert_raises(error=SpecialFunctionError.domain(0)):
            _ = chebyshev_approximate(note, tolerance=tol)
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = chebyshev_approximate(note, tolerance=nan[.float64]())
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = chebyshev_interpolate(note, 1, 2, 1)
    assert_equal(len(seen), 19)


def test_rescale_values_and_coordinates() raises:
    var tiny = Float64(5e-324)
    var big = Float64.max_finite

    def tiny_value(x: Float64) {tiny} -> Float64:
        return tiny

    def huge(x: Float64) {big} -> Float64:
        return big

    def normalized(x: Float64) {big} -> Float64:
        return x / big

    var y = chebyshev_interpolate(tiny_value, 32)
    assert_equal(y.coefficients()[0], 2 * tiny)
    assert_equal(y.value(0), tiny)
    var s = chebyshev_interpolate(normalized, 16, -big, big)
    assert_true(abs(s.value(big) - 1) < 1e-14)
    assert_equal(s.value(0), 0)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = chebyshev_interpolate(huge, 8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
