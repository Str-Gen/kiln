"""Type identities and independent exponent arrays for dimension algebra."""

from std.testing import TestSuite, assert_equal, assert_true
from datastructures import DimensionSystem, DimensionBase, Dimension


struct Pixel(DimensionBase):
    comptime symbol: StaticString = "px"


struct Time(DimensionBase):
    comptime symbol: StaticString = "s"


struct Counts(DimensionBase):
    comptime symbol: StaticString = "ct"


comptime S = DimensionSystem[Pixel, Time, Counts]
comptime L = S.Base[Pixel]
comptime T = S.Base[Time]
comptime C = S.Base[Counts]


def test_closure_and_cancellation() raises:
    var speed = L() / T()
    var area = L() * L()
    var flux = C() / (T() * area)
    var expected: Dimension[S, -2, -1, 1] = flux
    var back: C = expected * area * T()
    var scalar: S.Scalar = back / C()
    assert_true(scalar.is_scalar())
    assert_equal(String(scalar), "1")
    assert_equal(String(flux), "px^-2 s^-1 ct")
    assert_equal(String(speed), "px s^-1")
    assert_equal(String(speed.power[-1]()), "px^-1 s")
    assert_equal(String(area.root[2]()), "px")
    comptime assert type_of(C() * T()) == type_of(T() * C())
    comptime assert type_of(L() * (T() * C())) == type_of((C() * L()) * T())
    comptime assert type_of(L().power[0]()) == S.Scalar
    comptime assert type_of(L().power[1]()) == L


def test_signed_powers_and_exact_roots() raises:
    comptime D = Dimension[S, -3, 1, 7]
    comptime for p in [-11, -4, -1, 0, 1, 2, 7]:
        var x = D().power[p]()
        var expected: Dimension[S, -3 * p, p, 7 * p] = x
        assert_equal(expected.exponent[Counts](), 7 * p)
        assert_equal(expected.powers()[0], -3 * p)
        comptime if p > 0:
            var y: D = x.root[p]()
            assert_equal(String(y), String(D()))
    var a = L().power[1024]()
    var b = T().power[-1024]()
    var product: Dimension[S, 1024, -1024, 0] = a * b
    var v: Dimension[S, 1, -1, 0] = product.root[1024]()
    assert_equal(String(v), "px s^-1")


def test_against_arrays() raises:
    comptime for p in [-5, -1, 0, 2, 7]:
        comptime for q in [-3, 0, 1]:
            var a = Dimension[S, p, q, -p]()
            var b = Dimension[S, 1 - p, q, p + q]()
            var sum = (a * b).powers()
            var difference = (a / b).powers()
            var x = a.powers()
            var y = b.powers()
            for i in range(3):
                assert_equal(sum[i], x[i] + y[i])
                assert_equal(difference[i], x[i] - y[i])
            var back: Dimension[S, p, q, -p] = (a * b) / b
            assert_equal(String(back), String(a))
            assert_true((a / a).is_scalar())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
