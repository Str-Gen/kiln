"""Coordinate tuples keep each classifier's own input type."""

from std.math import nan, inf, nextafter
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    BinningAxis,
    IntegerAxis,
    HistogramAxis,
    HistogramError,
    VariableAxis,
    CategoryAxis,
    MixedAxes,
    VariableHistogram,
    CategoryHistogram,
)


def test_axes_and_owned_arguments() raises:
    var labels: List[String] = ["one", "two", "three"]
    var edges: List[Float64] = [-4, -2, 0, 9]
    var a = VariableAxis(edges)
    var b = CategoryAxis[String](labels)
    var old = VariableHistogram(edges)
    var cats = CategoryHistogram[String](labels)
    var axes = MixedAxes((IntegerAxis(-3, 4), HistogramAxis(4, -2, 2), a^, b^))
    labels[0] = "changed"
    edges[0] = 1
    assert_equal(axes.bins(), [7, 4, 3, 3])
    var copy = axes.copy()
    var va = axes.source_axis[2]()
    var ca = axes.source_axis[3]()
    assert_equal(va.edge(0), -4.0)
    assert_equal(va.edge(3), 9.0)
    assert_equal(ca.label(0), String("one"))
    var top = inf[.float64]()
    for x in [
        -top,
        Float64(-4),
        -2,
        nextafter(Float64(0), -top),
        0,
        3,
        9,
        top,
        nan[.float64](),
    ]:
        for label in ["two", "one", "new"]:
            var word = String(label)
            var key = copy.indices((Int.max, x, x, word.copy()))
            assert_equal(key[0], 7)
            assert_equal(key[1], HistogramAxis(4, -2, 2).index(x))
            assert_equal(key[2], old.index(x))
            assert_equal(key[3], cats.index(word))
    assert_equal(
        axes.indices((Int.min, -2.0, -2.0, String("three"))), [-1, 0, 1, 2]
    )


def test_exact_large_integer_and_repeated_axes() raises:
    var m = Int.max
    var a = IntegerAxis(m - 4, m)
    var b = IntegerAxis(Int.min, Int.min + 3)
    var axes = MixedAxes((a, b, a))
    for k in range(4):
        assert_equal(
            axes.indices((m - 4 + k, Int.min + k, m - 1 - k)), [k, k, 3 - k]
        )
    assert_equal(axes.indices((m - 5, m, m)), [-1, 3, 4])


@fieldwise_init
struct _Parity(BinningAxis, ImplicitlyCopyable):
    comptime Coordinate = UInt64
    comptime ordered = False

    def __len__(self) -> Int:
        return 2

    def index(self, x: UInt64) -> Int:
        return Int(x & 1)


def test_custom_and_empty_categories() raises:
    var axes = MixedAxes((_Parity(), CategoryAxis[Int](List[Int]())))
    assert_equal(axes.indices((UInt64.max, 10)), [1, 0])
    assert_equal(axes.bins(), [2, 0])
    var single = MixedAxes((_Parity(),))
    assert_equal(single.indices((UInt64(40),))[0], 0)


def test_invalid_axes_and_bounds() raises:
    comptime E = HistogramError
    with assert_raises(error=E.invalid_axis):
        _ = CategoryAxis[Int]([1, 2, 1])
    var cases: List[List[Float64]] = [
        [],
        [1],
        [1, 1],
        [0, inf[.float64]()],
        [nan[.float64](), 1],
    ]
    for edges in cases:
        with assert_raises(error=E.invalid_axis):
            _ = VariableAxis(edges)
    var a = CategoryAxis[Int]([3, 5])
    var b = VariableAxis([1, 2])
    for i in [-1, 2, Int.max]:
        with assert_raises(error=E.invalid_index):
            _ = a.label(i)
        with assert_raises(error=E.invalid_index):
            _ = b.edge(i)


def test_compact_snapshots() raises:
    var labels = List[String](capacity=65537)
    var edges = List[Float64](capacity=65537)
    labels.append("red")
    labels.append("blue")
    edges.append(0)
    edges.append(2)
    var categories = CategoryAxis[String](labels)
    var variable = VariableAxis(edges)
    labels.clear()
    edges.clear()
    assert_equal(categories.label(1), String("blue"))
    assert_equal(variable.edge(1), 2.0)
    assert_true(categories._labels.capacity() <= 8)
    assert_true(variable._edges.capacity() <= 8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
