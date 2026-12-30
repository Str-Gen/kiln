"""Owned cell cycles compared with new-table projection."""

from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    IntegerAxis,
    HistogramAxis,
    CategoryAxis,
    VariableAxis,
    FlowBins,
    MixedAxes,
    MixedHistogram,
    WeightedBins,
)


def test_typed_cycles() raises:
    for m in range(32):
        var a = Bool(m & 1)
        var b = Bool(m & 2)
        var c = Bool(m & 4)
        var d = Bool(m & 8)
        var e = Bool(m & 16)
        var h = MixedHistogram(
            MixedAxes(
                (
                    IntegerAxis(0, 5),
                    VariableAxis([0, 5, 11]),
                    CategoryAxis[String](["X", "Y", "Z"]),
                )
            ),
            [FlowBins(a, b), FlowBins(c, d), FlowBins(False, e)],
        )
        for i in range(-1, 6):
            for j in range(-1, 3):
                for k in range(4):
                    var tag = String(
                        "X" if k
                        == 0 else "Y" if k
                        == 1 else "Z" if k
                        == 2 else "?"
                    )
                    _ = h.fill(
                        (i, Float64(6 * j), tag^),
                        UInt64(1 + (i + 1) * 16 + (j + 1) * 4 + k),
                    )
        var saved = h.copy()
        var expected = h.project[2, 0, 1]()
        var addr = Int(h._cells._data.unsafe_ptr())
        var p = h^.permute[2, 0, 1]()
        assert_equal(Int(p._cells._data.unsafe_ptr()), addr)
        assert_equal(p.shape(), expected.shape())
        assert_equal(p._cells._data, expected._cells._data)
        assert_equal(p.indices((String("Y"), 3, 5.0)), [1, 3, 1])
        var q = p^.permute[1, 2, 0]()
        assert_equal(Int(q._cells._data.unsafe_ptr()), addr)
        assert_equal(q._cells._data, saved._cells._data)
        var same = q^.permute[0, 1, 2]()
        assert_equal(same._cells._data, saved._cells._data)


def test_squared_and_prime_dimensions() raises:
    var off = FlowBins(False, False)
    for n in [1, 2, 3, 7, 8, 9, 16, 31, 32, 63, 64, 65]:
        for m in [1, 3, 8, 17, 64]:
            var h = MixedHistogram(
                MixedAxes((IntegerAxis(0, n), IntegerAxis(0, m))), [off, off]
            )
            for i in range(n):
                for j in range(m):
                    _ = h.fill((i, j), UInt64(i * m + j + 1))
            var y = h^.permute[1, 0]()
            assert_equal(y.shape(), [m, n])
            for i in range(n):
                for j in range(m):
                    assert_equal(y.at([j, i]), UInt64(i * m + j + 1))


def test_windows_policies_and_empty() raises:
    var axes = MixedAxes((IntegerAxis(-3, 6), HistogramAxis(4, 0, 1)))
    var h = MixedHistogram[*type_of(axes).Axes, P=WeightedBins](axes^)
    _ = h.fill((1, 0.5), -0.25)
    var (g, _) = h.rebin[0](2)
    var (s, _) = g.slice[0](1, 5)
    var p = s^.permute[1, 0]()
    assert_equal(p.bin_range(1), (2, 9))
    assert_equal(p.indices((0.5, 1)), [2, 1])
    assert_equal(p.at([2, 1]).sum_weights, -0.25)
    assert_true(p.fill((0.5, 1)))
    assert_equal(p.at([2, 1]).sum_squares, 1.0625)
    var off = FlowBins(False, False)
    var z = MixedHistogram(
        MixedAxes((CategoryAxis[Int]([]), IntegerAxis(1, 8))), [off, off]
    )
    var r = z^.permute[1, 0]()
    assert_equal(r.shape(), [7, 0])
    assert_equal(len(r), 0)


def test_permuted_contiguous_suffix() raises:
    var off = FlowBins(False, False)
    for n in [1, 2, 3, 7, 8, 11, 15, 16, 17, 31, 32, 63, 64, 65, 257]:
        for m in [1, 2, 5, 13]:
            var h = MixedHistogram(
                MixedAxes(
                    (
                        IntegerAxis(0, 7),
                        IntegerAxis(0, m),
                        IntegerAxis(0, 2),
                        IntegerAxis(0, n),
                    )
                ),
                [off, off, off, off],
            )
            for i in range(len(h)):
                h._cells._data[i] = UInt64(i + 1)
            var expect = h.project[1, 0, 2, 3]()
            var p = h^.permute[1, 0, 2, 3]()
            assert_equal(p._cells._data, expect._cells._data)
            var q = p^.permute[1, 0, 2, 3]()
            for i in range(len(q)):
                assert_equal(q._cells._data[i], UInt64(i + 1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
