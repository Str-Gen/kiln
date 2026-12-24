from std.math import inf, nan, exp, sin, cos, log, sqrt
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    TaylorJet,
    JetFunction,
    DifferentiationError,
    jet_derivatives,
)


struct _Square(JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        return x * x


struct _ExpSin(JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        var s, _ = x.sincos()
        return s * x.exp()


def _close(a: Float64, b: Float64) raises:
    assert_true(abs(a - b) <= 2e-11 * (1 + abs(b)))


def test_scaled_derivatives_and_seeds() raises:
    comptime J = TaylorJet[6]
    var x = J.variable(2)
    var y = x * x * x
    var raw: List[Float64] = [8, 12, 6, 1, 0, 0, 0]
    var expected: List[Float64] = [8, 12, 12, 6, 0, 0, 0]
    for k in range(7):
        assert_equal(y.coefficient(k), raw[k])
        assert_equal(y.derivative(k), expected[k])
    var direction = J.seeded(2, -3)
    var f = direction * direction * direction
    assert_equal(f.derivative(3), -162.0)
    assert_equal(f.derivative(2), 108.0)
    assert_equal((J(7) - x).derivative(1), -1.0)
    assert_equal((-x).value(), -2.0)
    assert_equal(TaylorJet[0].variable(-5).value(), -5.0)


def test_reciprocal_and_maximum_order() raises:
    comptime J = TaylorJet[16]
    var x = J.variable(0)
    var geometric = J(1) / (J(1) - x)
    var e = x.exp()
    var fact = Float64(1)
    for k in range(17):
        assert_equal(geometric.coefficient(k), Float64(1))
        assert_equal(geometric.derivative(k), fact)
        _close(e.derivative(k), 1)
        fact *= Float64(k + 1)


def test_regular_elementary_functions() raises:
    comptime J = TaylorJet[6]
    for i in range(-32, 33):
        var a = Float64(i) / 32
        var x = J.variable(a)
        var s, c = x.sincos()
        var y = x + J(2)
        var z = y.sqrt()
        var square = z * z
        var l = y.log()
        var e = l.exp()
        var fact = Float64(1)
        var inv = Float64(1)
        _close(l.value(), log(a + 2))
        _close(z.value(), sqrt(a + 2))
        for k in range(7):
            var sign = Float64(1 if (k // 2) % 2 == 0 else -1)
            _close(s.derivative(k), sign * (cos(a) if k % 2 else sin(a)))
            _close(c.derivative(k), sign * (-sin(a) if k % 2 else cos(a)))
            _close(e.derivative(k), y.derivative(k))
            _close(square.derivative(k), y.derivative(k))
            if k:
                inv /= a + 2
                _close(l.derivative(k), fact * inv)
                fact *= -Float64(k)


def test_batch_widths_unaligned_and_tail() raises:
    for size in range(34):
        var data = List[Float64]()
        data.append(nan[DType.float64]())
        for i in range(size):
            data.append(Float64(i) / 16 - 1)
        data.append(inf[DType.float64]())
        var a = Span(data)[1 : size + 1]
        comptime for w in [1, 2, 4, 8]:
            var y = jet_derivatives[2, w, _ExpSin](a)
            var z = jet_derivatives[1, w, _Square](a)
            assert_equal(len(y), size)
            assert_equal(len(z), size)
            for i in range(size):
                _close(y[i], 2 * exp(a[i]) * cos(a[i]))
                assert_equal(z[i], 2 * a[i])


def test_finite_and_domain_contract() raises:
    comptime E = DifferentiationError
    comptime J = TaylorJet[4]
    with assert_raises(error=E.nonfinite_input()):
        _ = J.variable(inf[DType.float64]())
    with assert_raises(error=E.nonfinite_input()):
        _ = J.seeded(1, nan[DType.float64]())
    with assert_raises(error=E.invalid_derivative(5)):
        _ = J(0).derivative(5)
    with assert_raises(error=E.invalid_derivative(-1)):
        _ = J(0).coefficient(-1)
    with assert_raises(error=E.domain_error()):
        _ = J(1) / J(-0.0)
    with assert_raises(error=E.domain_error()):
        _ = J.variable(0).sqrt()
    with assert_raises(error=E.domain_error()):
        _ = J(-1).log()
    with assert_raises(error=E.nonfinite_result()):
        _ = J(1e300) * J(1e300)
    with assert_raises(error=E.nonfinite_result()):
        _ = J(901).exp()
    with assert_raises(error=E.nonfinite_result()):
        _ = (J.seeded(0, 1e154) * J.seeded(0, 1e154)).derivative(2)
    var a: List[Float64] = [1, 2, 3, 4, nan[DType.float64]()]
    with assert_raises(error=E.nonfinite_input()):
        _ = jet_derivatives[1, 4, _Square](a)
    with assert_raises(error=E.nonfinite_input()):
        _ = jet_derivatives[1, 8, _Square](a)
    with assert_raises(error=E.nonfinite_input()):
        _ = TaylorJet[3, 4].variable(
            SIMD[.float64, 4](1, 2, nan[DType.float64](), 3)
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
