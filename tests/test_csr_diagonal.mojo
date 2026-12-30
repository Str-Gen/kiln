"""Signed sparse diagonals against dense coordinates and Span search."""

from std.testing import TestSuite, assert_equal, assert_true
from std.memory import bitcast
from datastructures import CSRMatrix, SparseEntry, csr_diagonal


def test_offsets_against_dense() raises:
    var s = UInt64(20261230)
    for m in [0, 1, 2, 7, 31]:
        for n in [0, 1, 2, 8, 33]:
            var entries = List[SparseEntry]()
            var model = List[Float64](length=m * n, fill=0)
            for _ in range(m * n):
                s = s * 6364136223846793005 + 1442695040888963407
                var i = Int(s % UInt64(m))
                var j = Int((s >> 32) % UInt64(n))
                var x = Float64(Int((s >> 24) % 9) - 4) / 4
                entries.append(SparseEntry(i, j, x))
                model[i * n + j] += x
            var a = CSRMatrix(m, n, entries)
            var transpose = a.transpose()
            for off in range(-m - 2, n + 3):
                var d = csr_diagonal(a, off)
                var t = csr_diagonal(transpose, -off)
                var count = 0
                var length = 0
                for i in range(m):
                    for j in range(n):
                        if j - i != off:
                            continue
                        var expected = model[i * n + j]
                        assert_equal(d[length], expected)
                        assert_equal(t[length], expected)
                        if expected != 0:
                            assert_equal(d.indices()[count], length)
                            assert_equal(d.values()[count], expected)
                            count += 1
                        length += 1
                assert_equal(len(d), length)
                assert_equal(len(t), length)
                assert_equal(d.nnz(), count)
                assert_equal(t.nnz(), count)


def test_pinned_span_search() raises:
    var entries = List[SparseEntry]()
    for row in range(12):
        for j in range(row % 4, 1027, 5):
            entries.append(SparseEntry(row, j, Float64(1 + j)))
    var a = CSRMatrix(13, 1027, entries)
    for offset in range(0, 1015):
        var d = csr_diagonal(a, offset)
        for i in range(13):
            var start = a.row_offsets()[i]
            var stop = a.row_offsets()[i + 1]
            var col = i + offset
            var pos = a.column_indices()[start:stop].binary_search_by(
                lambda x: Int(x > col) - Int(x < col)
            )
            if pos:
                assert_equal(d[i], a.values()[start + pos.value()])
            else:
                assert_equal(d[i], 0.0)


def test_signed_limits_and_holes() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var entries: List[SparseEntry] = [
        SparseEntry(1, Int.max - 1, tiny),
        SparseEntry(1, 1, 5),
        SparseEntry(1, 1, -5),
        SparseEntry(2, 0, -1),
    ]
    var a = CSRMatrix(3, Int.max, entries)
    var last = csr_diagonal(a, Int.max - 2)
    assert_equal(len(last), 2)
    assert_equal(last.nnz(), 1)
    assert_equal(last[1], tiny)
    assert_equal(csr_diagonal(a).nnz(), 0)
    assert_equal(len(csr_diagonal(a)), 3)
    assert_equal(csr_diagonal(a, -2)[0], -1.0)
    for offset in [Int.min, Int.min + 1, -3, Int.max]:
        assert_equal(len(csr_diagonal(a, offset)), 0)
    assert_equal(a.nnz(), 2)


def test_independent_result() raises:
    var entries: List[SparseEntry] = [
        SparseEntry(0, 0, 2),
        SparseEntry(1, 1, 3),
    ]
    var a = CSRMatrix(2, 2, entries)
    var d = csr_diagonal(a)
    a = CSRMatrix(0, 0)
    assert_equal(d[0], 2.0)
    assert_equal(d[1], 3.0)
    assert_true(len(csr_diagonal(a)) == 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
