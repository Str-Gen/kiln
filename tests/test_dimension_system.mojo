"""Variadic user-defined bases with nominal identity and stable order."""

from std.testing import TestSuite, assert_equal, assert_true
from datastructures import DimensionBase, DimensionSystem, Dimension


struct Frame(DimensionBase):
    comptime symbol: StaticString = "fr"


struct Tick(DimensionBase):
    comptime symbol: StaticString = "tick"


struct Channel(DimensionBase):
    comptime symbol: StaticString = "ch"


struct Other(DimensionBase):
    comptime symbol: StaticString = "fr"


comptime S = DimensionSystem[Frame, Tick, Channel]
comptime R = DimensionSystem[Channel, Tick, Frame]


def test_named_basis() raises:
    comptime assert S.rank == 3
    comptime assert S.index[Frame]() == 0
    comptime assert S.index[Tick]() == 1
    comptime assert S.index[Channel]() == 2
    comptime assert R.index[Frame]() == 2
    comptime assert S.Base[Frame] == Dimension[S, 1, 0, 0]
    comptime assert S.Base[Tick] == Dimension[S, 0, 1, 0]
    comptime assert R.Base[Frame] == Dimension[R, 0, 0, 1]
    comptime assert S.Base[Frame] != R.Base[Frame]
    comptime assert (
        S.Base[Frame] != DimensionSystem[Other, Tick, Channel].Base[Other]
    )
    var x = S.Base[Channel]()
    assert_equal(x.exponent[Channel](), 1)
    assert_equal(x.exponent[Tick](), 0)
    assert_equal(String(x), "ch")
    assert_equal(String(S.Base[Frame]()), "fr")


def test_scalar_and_edges() raises:
    comptime Single = DimensionSystem[Tick]
    comptime assert Single.Scalar == Dimension[Single, 0]
    comptime assert S.Scalar == Dimension[S, 0, 0, 0]
    var empty = S.Scalar()
    assert_true(empty.is_scalar())
    assert_equal(String(empty), "1")
    assert_equal(String(Single.Base[Tick]()), "tick")
    var x = Dimension[S, -1024, 0, 1024]()
    assert_equal(String(x), "fr^-1024 ch^1024")
    assert_equal(x.exponent[Frame](), -1024)
    assert_equal(x.exponent[Channel](), 1024)
    assert_true(not x.is_scalar())


def test_exponent_vector() raises:
    comptime for p in [-2, -1, 0, 1, 2]:
        comptime for q in [-3, 0, 3]:
            var x = Dimension[S, p, q, -p]()
            var expected: Array[Int, 3] = [p, q, -p]
            var powers = x.powers()
            for i in range(3):
                assert_equal(powers[i], expected[i])
            powers[1] += 1
            assert_equal(x.exponent[Tick](), q)
            assert_equal(x.is_scalar(), p == 0 and q == 0)
    assert_equal(String(Dimension[S, 1, -1, 2]()), "fr tick^-1 ch^2")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
