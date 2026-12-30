from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import CSRMatrix, SparseEntry, csr_matmul


def _source(
    m: Int, n: Int, seed: Int, density: Int
) raises -> Tuple[CSRMatrix, List[Float64]]:
    var flat = List[Float64]()
    var entries = List[SparseEntry]()
    for i in range(m):
        for j in range(n):
            var mix = (i * 17 + j * 31 + i * j * 7 + seed * 79) % 101
            var value = Float64(mix % 17 - 8) if mix < density else Float64(0)
            flat.append(value)
            if value != 0:
                entries.append(SparseEntry(i, j, value))
    return CSRMatrix(m, n, entries), flat^


def _compare(m: Int, d: Int, n: Int, seed: Int, density: Int) raises:
    var (a, x) = _source(m, d, seed, density)
    var (b, y) = _source(d, n, seed + 7, density)
    comptime for w in [1, 2, 4, 8, 16]:
        var product = csr_matmul[w](a, b)
        assert_equal(product.rows(), m)
        assert_equal(product.cols(), n)
        var seen = 0
        for i in range(m):
            assert_equal(product.row_offsets()[i], seen)
            for j in range(n):
                var total = Float64(0)
                for k in range(d):
                    total += x[i * d + k] * y[k * n + j]
                assert_equal(product[i, j], total)
                if total != 0:
                    assert_equal(product.column_indices()[seen], j)
                    assert_equal(product.values()[seen], total)
                    seen += 1
        assert_equal(product.row_offsets()[m], seen)
        assert_equal(product.nnz(), seen)


def test_dense_oracle() raises:
    for m in range(6):
        for d in range(8):
            for n in range(9):
                _compare(m, d, n, 2 * m + 7 * d + n, 11 * m + 5 * d + n)
    for n in range(14, 36):
        for density in [3, 20, 71, 101]:
            _compare(5, 19, n, 27, density)


def test_cancellation_and_tail() raises:
    var x: List[SparseEntry] = [
        SparseEntry(0, 1, -1),
        SparseEntry(0, 0, 1),
        SparseEntry(2, 0, 2),
    ]
    var y = List[SparseEntry]()
    for j in range(57):
        y.append(SparseEntry(0, 2 * j, Float64(j + 1)))
        y.append(SparseEntry(1, 2 * j, Float64(j + 1)))
    y.append(SparseEntry(1, 1, 9))
    var a = CSRMatrix(4, 2, x)
    var b = CSRMatrix(2, 114, y)
    comptime for w in [1, 2, 4, 8, 16]:
        var c = csr_matmul[w](a, b)
        assert_equal(c.nnz(), 58)
        assert_equal(c[0, 1], -9)
        assert_equal(c[2, 112], 114)
        assert_equal(c.row_offsets()[1], 1)
        assert_equal(c.row_offsets()[2], 1)
        assert_equal(c.row_offsets()[3], 58)
        assert_equal(c.row_offsets()[4], 58)
        for j in range(57):
            assert_equal(c.column_indices()[j + 1], 2 * j)


def test_extreme_column_count() raises:
    var x: List[SparseEntry] = [
        SparseEntry(0, 0, 2),
        SparseEntry(0, 1, 1),
        SparseEntry(1, 0, -1),
    ]
    var y: List[SparseEntry] = [
        SparseEntry(0, Int.max - 1, 4),
        SparseEntry(1, 2, 3),
        SparseEntry(1, Int.max - 1, -8),
    ]
    var a = CSRMatrix(2, 2, x)
    var b = CSRMatrix(2, Int.max, y)
    var c = csr_matmul[4](a, b)
    assert_equal(c.cols(), Int.max)
    assert_equal(c.nnz(), 2)
    assert_equal(c[0, 2], 3)
    assert_equal(c[0, Int.max - 1], 0)
    assert_equal(c[1, Int.max - 1], -4)
    assert_equal(csr_matmul(CSRMatrix(0, 2), b).nnz(), 0)


def test_fused_order() raises:
    # First add -1, then multiply (1+2^-27)(1-2^-27) and add once.
    var eps = Float64(1) / Float64(1 << 27)
    var x: List[SparseEntry] = [
        SparseEntry(0, 0, -1),
        SparseEntry(0, 1, 1 + eps),
    ]
    var a = CSRMatrix(1, 2, x)
    for n in [19, Int.max]:
        var y = List[SparseEntry]()
        for j in range(19):
            y.append(SparseEntry(0, j, 1))
            y.append(SparseEntry(1, j, 1 - eps))
        var b = CSRMatrix(2, n, y)
        comptime for w in [1, 2, 4, 8, 16]:
            var c = csr_matmul[w](a, b)
            assert_equal(c.nnz(), 19)
            for v in c.values():
                assert_equal(v, -eps * eps)


def test_errors_and_preservation() raises:
    var x: List[SparseEntry] = [SparseEntry(0, 0, Float64.max_finite)]
    var a = CSRMatrix(1, 1, x)
    with assert_raises():
        _ = csr_matmul(a, CSRMatrix(0, 1))
    var y = List[SparseEntry]()
    for j in range(17):
        y.append(SparseEntry(0, j, Float64(2 if j == 15 else 1)))
    for n in [17, Int.max]:
        var b = CSRMatrix(1, n, y)
        with assert_raises():
            _ = csr_matmul[8](a, b)
        assert_equal(a[0, 0], Float64.max_finite)
        assert_equal(b[0, 15], 2)


def test_merged_rows_and_nonassociativity() raises:
    # Each stream spans the entire column domain. Several columns are
    # shared by all streams, and each stream has unique live columns.
    var a_data = List[SparseEntry]()
    var b_data = List[SparseEntry]()
    for row in range(41):
        a_data.append(SparseEntry(0, row, 1))
        if row % 3:
            a_data.append(SparseEntry(1, row, -1))
        b_data.append(SparseEntry(row, 0, Float64(row + 1)))
        b_data.append(SparseEntry(row, row + 7, 2))
        if row < 3:
            var x = (
                Float64(1e100) if row
                == 0 else Float64(1) if row
                == 1 else Float64(-1e100)
            )
            b_data.append(SparseEntry(row, Int.max - 2, x))
        b_data.append(
            SparseEntry(row, Int.max - 1, Float64(1 if row % 2 == 0 else -1))
        )
    var a = CSRMatrix(3, 41, a_data)
    var b = CSRMatrix(41, Int.max, b_data)
    var c = csr_matmul[8](a, b)
    assert_equal(c[0, 0], 861)
    assert_equal(c[0, Int.max - 2], 0)
    assert_equal(c[0, Int.max - 1], 1)
    assert_equal(c[1, Int.max - 2], Float64(1e100))
    assert_equal(c.row_offsets()[1], 43)
    assert_equal(c.row_offsets()[2], c.nnz())
    for i in range(41):
        assert_equal(c[0, i + 7], 2)
        assert_equal(c[1, i + 7], Float64(-2 if i % 3 else 0))


def test_scattered_rows_against_ordered_model() raises:
    # Each row merges products * levels past 31 streams, so column counts
    # on both sides of that work choose either method, or change midway.
    var state = UInt64(909)
    for streams in [31, 32, 70, 130]:
        for n in [2500, 9000, 40000, Int.max]:
            for shared in [False, True]:
                var x = List[SparseEntry]()
                var y = List[SparseEntry]()
                for i in range(7):
                    for k in range(streams):
                        state = (
                            state * 6364136223846793005 + 1442695040888963407
                        )
                        var v = Float64(Int(state >> 40) % 2001 - 1000) / 7
                        # The fifth row selects compact right rows.
                        var row = k + (streams if i == 4 else 0)
                        if i != 2:
                            x.append(SparseEntry(i, row, v))
                for k in range(2 * streams):
                    for j in range(4):
                        state = (
                            state * 6364136223846793005 + 1442695040888963407
                        )
                        var v = Float64(Int(state >> 40) % 2001 - 1000) / 3
                        var col = Int(state >> 11) % 40
                        if k < streams:
                            col = (
                                col
                                * (n // 40) if shared else Int(state >> 9)
                                % n
                            )
                        y.append(SparseEntry(k, col, v))
                    # Pairs of rows cancel here in rows of equal weights.
                    y.append(SparseEntry(k, n - 1, Float64(1 if k % 2 else -1)))
                for k in range(streams):
                    x.append(SparseEntry(7, k, 1))
                var a = CSRMatrix(8, 2 * streams, x)
                var b = CSRMatrix(2 * streams, n, y)
                var c = csr_matmul[4](a, b)
                var seen = 0
                for i in range(8):
                    var totals = Dict[Int, Float64]()
                    for k in range(a.row_offsets()[i], a.row_offsets()[i + 1]):
                        var row = a.column_indices()[k]
                        for p in range(
                            b.row_offsets()[row], b.row_offsets()[row + 1]
                        ):
                            var col = b.column_indices()[p]
                            totals[col] = a.values()[k].fma(
                                b.values()[p], totals.get(col, 0)
                            )
                    var columns = List[Int]()
                    for item in totals.items():
                        if item.value != 0:
                            columns.append(item.key)
                    sort(columns)
                    assert_equal(c.row_offsets()[i], seen)
                    for col in columns:
                        assert_equal(c.column_indices()[seen], col)
                        assert_equal(c.values()[seen], totals[col])
                        seen += 1
                assert_equal(c.nnz(), seen)
                assert_equal(c.row_offsets()[8], seen)


def test_scattered_overflow() raises:
    var x = List[SparseEntry]()
    var y = List[SparseEntry]()
    for k in range(64):
        for i in range(9):
            x.append(SparseEntry(i, k, 1))
        y.append(SparseEntry(k, 0, 1))
        y.append(SparseEntry(k, 600 + k, 1))
        y.append(SparseEntry(k, 1999, 0.5 * Float64.max_finite))
    var b = CSRMatrix(64, 2000, y)
    with assert_raises():
        _ = csr_matmul(CSRMatrix(9, 64, x), b)


def test_alias_and_shifted_compact_workspace() raises:
    var (a, flat) = _source(11, 11, 41, 58)
    var c = csr_matmul[4](a, a)
    for i in range(11):
        for j in range(11):
            var total = Float64(0)
            for k in range(11):
                total += flat[i * 11 + k] * flat[k * 11 + j]
            assert_equal(c[i, j], total)
    var entries: List[SparseEntry] = [
        SparseEntry(0, 0, 1),
        SparseEntry(1, 1, 1),
        SparseEntry(2, 0, -1),
    ]
    var b = CSRMatrix(3, 2, entries)
    var rhs = List[SparseEntry]()
    for j in range(35):
        rhs.append(SparseEntry(0, Int.max - 35 + j, Float64(j + 1)))
        if j % 3 == 0:
            rhs.append(SparseEntry(1, j, -2))
    var d = csr_matmul[8](b, CSRMatrix(2, Int.max, rhs))
    assert_equal(d.nnz(), 82)
    for j in range(35):
        assert_equal(d[0, Int.max - 35 + j], Float64(j + 1))
        assert_equal(d[2, Int.max - 35 + j], Float64(-(j + 1)))
        assert_equal(d[1, j], Float64(-2 if j % 3 == 0 else 0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
