"""Independent dictionary and single-row CSR models for compressed vectors."""

from std.math import inf, ldexp, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    CSRMatrix,
    MatrixError,
    SparseEntry,
    SparseVector,
    SparseVectorEntry as Entry,
)


def test_dictionary_and_csr() raises:
    var state = UInt64(20261229)
    for n in [0, 1, 2, 7, 37, 127]:
        for count in [0, 1, 13, 63, 64, 65, 509]:
            var pairs: List[Entry] = [Entry(-1, 0)]
            var triples = List[SparseEntry]()
            var model = Dict[Int, Float64]()
            for _ in range(count if n else 0):
                state = state * 6364136223846793005 + 1442695040888963407
                var i = Int(state >> 32) % n
                var v = Float64(Int(state % 17) - 8) / 8
                pairs.append(Entry(i, v))
                triples.append(SparseEntry(0, i, v))
                model[i] = model.get(i, 0) + v
            var keys = List[Int]()
            for i in model:
                if model[i] != 0:
                    keys.append(i)
            sort(keys)
            var a = CSRMatrix(1, n, triples)
            for _ in range(2):
                var x = SparseVector(n, pairs[1:])
                assert_equal(len(x), n)
                assert_equal(x.nnz(), a.nnz())
                assert_equal(x.nnz(), len(keys))
                assert_equal(len(x.indices()), x.nnz())
                assert_equal(len(x.values()), x.nnz())
                for k in range(x.nnz()):
                    assert_equal(x.indices()[k], keys[k])
                    assert_equal(x.indices()[k], a.column_indices()[k])
                    assert_equal(x.values()[k], model[keys[k]])
                    assert_equal(x.values()[k], a.values()[k])
                for i in range(n):
                    assert_equal(x[i], model.get(i, 0))
                    assert_equal(x[i], a[0, i])
                pairs.reverse()
                var guard_entry = pairs.pop()
                pairs.insert(0, guard_entry)


def test_large_dimension_and_copy() raises:
    var empty = SparseVector(Int.max)
    assert_equal(len(empty), Int.max)
    assert_equal(empty.nnz(), 0)
    assert_equal(len(empty.values()), 0)
    assert_equal(empty[Int.max - 1], Float64(0))
    var items: List[Entry] = [
        Entry(Int.max - 1, 4),
        Entry(5, -0.0),
        Entry(1, 2),
    ]
    var x = SparseVector(Int.max, items)
    assert_equal(items[0].index, Int.max - 1)
    items.clear()
    var y = x.copy()
    x = SparseVector(0)
    assert_equal(y.nnz(), 2)
    assert_equal(y[1], Float64(2))
    assert_equal(y[Int.max - 1], Float64(4))
    assert_equal(bitcast[.uint64](y[5]), UInt64(0))
    assert_equal(len(x.indices()), 0)
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = x[0]
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = y[Int.max]
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = y[-1]


def test_exact_runs() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var peak = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var half = ldexp(Float64(1), -53)
    for residual in [tiny, -tiny, peak, -peak, Float64(0)]:
        var items: List[Entry] = [
            Entry(0, peak),
            Entry(0, peak),
            Entry(0, residual),
            Entry(0, -peak),
            Entry(0, -peak),
            Entry(1, 1),
            Entry(1, half),
            Entry(2, 1),
            Entry(2, 3 * half),
            Entry(3, -tiny),
            Entry(3, tiny),
        ]
        for _ in range(len(items)):
            var x = SparseVector(4, items)
            assert_equal(x.nnz(), 2 + Int(residual != 0))
            assert_equal(x[0], residual)
            assert_equal(x[1], Float64(1))
            assert_equal(x[2], 1 + 4 * half)
            assert_equal(bitcast[.uint64](x[3]), UInt64(0))
            var last = items.pop()
            items.insert(0, last)


def test_checked_inputs() raises:
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = SparseVector(-1)
    for i in [-1, 2, Int.max]:
        var bad: List[Entry] = [Entry(1, 3), Entry(i, 0)]
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = SparseVector(2, bad)
    for value in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        var bad: List[Entry] = [Entry(0, value)]
        with assert_raises(error=MatrixError.nonfinite_input()):
            _ = SparseVector(1, bad)
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = SparseVector(0, bad)
    var huge: List[Entry] = [Entry(0, 1e308), Entry(0, 1e308)]
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = SparseVector(1, huge)
    huge.append(Entry(1, 0))
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = SparseVector(1, huge)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
