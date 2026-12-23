"""Flat models and access checks for borrowed matrices."""

from std.collections import ImmSpan
from std.math import nan, inf, isnan, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    LUFactorization,
    triangular_solve,
    matmul,
    matmul_scalar,
    MatrixView,
    MatrixError,
)


def _check_const(
    data: ImmSpan[Int, _], rows: Int, cols: Int, pitch: Int
) raises:
    var view = MatrixView(data, rows, cols, row_stride=pitch, offset=1)
    var other = view.transpose()
    assert_equal(view.rows(), rows)
    assert_equal(view.cols(), cols)
    assert_equal(other.rows(), cols)
    assert_equal(other.cols(), rows)
    var twice = other.transpose()
    for i in range(rows):
        var direct = data[1 + i * pitch : 1 + i * pitch + cols]
        for j in range(cols):
            assert_equal(view[i, j], direct[j])
            assert_equal(other[j, i], direct[j])
            assert_equal(twice[i, j], direct[j])


def test_matrix_view_guarded_layouts() raises:
    for rows in range(10):
        for cols in range(12):
            for pad in range(5):
                var pitch = cols + pad
                var values = List[Int]()
                for k in range(2 + pitch * rows):
                    values.append(k)
                _check_const(values, rows, cols, pitch)
                var a = MatrixView(
                    Span(values), rows, cols, offset=1, row_stride=pitch
                )
                var b = a.transpose()
                for j in range(cols):
                    for i in range(rows):
                        b[j, i] = -a[i, j]
                assert_equal(values[0], 0)
                for k in range(1, len(values) - 1):
                    var guard_cell = (k - 1) % pitch >= cols
                    assert_equal(values[k], k if guard_cell else -k)
                assert_equal(values[len(values) - 1], len(values) - 1)


def test_matrix_view_stride_collision_oracle() raises:
    var flat = List[Int]()
    for k in range(33):
        flat.append(k)
    for n in range(1, 6):
        for m in range(1, 6):
            for a in range(-4, 5):
                for b in range(-4, 5):
                    var seen = List[Int]()
                    var valid = True
                    for i in range(n):
                        for j in range(m):
                            var pos = 16 + i * a + j * b
                            valid = (
                                valid
                                and pos >= 0
                                and pos < len(flat)
                                and pos not in seen
                            )
                            seen.append(pos)
                    var accepted = False
                    try:
                        var v = MatrixView(
                            Span(flat),
                            n,
                            m,
                            offset=16,
                            row_stride=a,
                            col_stride=b,
                        )
                        accepted = True
                        assert_true(valid)
                        for i in range(n):
                            for j in range(m):
                                assert_equal(v[i, j], seen[i * m + j])
                    except:
                        assert_true(not accepted and not valid)


def test_matrix_view_signed_slices_and_aliases() raises:
    var cells = List[Int]()
    for k in range(99):
        cells.append(k)
    var matrix = MatrixView(Span(cells), 9, 11)
    var s = matrix.slice(8, 1, 5, 4, row_step=-2, col_step=3)
    assert_equal(s.row_stride(), -22)
    assert_equal(s.col_stride(), 3)
    var t = s.transpose().slice(3, 4, 4, 3, row_step=-1, col_step=-2)
    for i in range(4):
        for j in range(3):
            assert_equal(t[i, j], 44 * j + 10 - 3 * i)
            t[i, j] = -t[i, j]
            assert_equal(matrix[4 * j, 10 - 3 * i], -(44 * j + 10 - 3 * i))
    var words: List[String] = ["a", "b", "c", "d"]
    var w = MatrixView(Span(words), 2, 2)
    var reversed_view = w.slice(1, 1, 2, 2, row_step=-1, col_step=-1)
    reversed_view[0, 0] = String("changed")
    assert_equal(w[1, 1], "changed")
    assert_equal(words[3], "changed")


def test_matrix_view_empty_and_checked_boundaries() raises:
    var flat: List[Int] = [2, 3, 7, 11, 13, 17]
    var v = MatrixView(Span(flat), 2, 3)
    var empty = v.slice(2, 3, 0, 0)
    assert_equal(empty.rows(), 0)
    assert_equal(empty.cols(), 0)
    var z = MatrixView(
        Span(flat), Int.max, 0, offset=len(flat), row_stride=Int.min
    )
    assert_equal(z.transpose().cols(), Int.max)
    var unit = MatrixView(
        Span(flat), 1, 1, row_stride=Int.min, col_stride=Int.max
    )
    assert_equal(
        unit.slice(0, 0, 1, 1, row_step=Int.max, col_step=Int.min)[0, 0], 2
    )
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = MatrixView(Span(flat), -1, 2)
    with assert_raises(error=MatrixError.overlapping_elements()):
        _ = MatrixView(Span(flat), 2, 2, row_stride=1, col_stride=1)
    with assert_raises(error=MatrixError.overlapping_elements()):
        _ = v.slice(0, 0, 2, 1, row_step=0)
    with assert_raises(error=MatrixError.storage_bounds()):
        _ = MatrixView(Span(flat), Int.max, Int.max)
    for bad in [Int.min, -1, Int.max]:
        with assert_raises(error=MatrixError.storage_bounds()):
            _ = MatrixView(Span(flat), 0, 1, offset=bad)
        with assert_raises(error=MatrixError.storage_bounds()):
            _ = MatrixView(Span(flat), 2, 3, row_stride=bad)
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = v[bad, 1]
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            v[0, bad] = 54
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = v.slice(0, 0, 1, 2, col_step=bad)
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = empty[0, 0]
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = v.slice(2, 0, 1, 1)
    assert_equal(flat[0], 2)
    assert_equal(flat[5], 17)


@fieldwise_init
struct _Entry(Movable):
    var field: Int


def test_matrix_view_noncopyable_and_interleaved() raises:
    var entries = List[_Entry]()
    for k in range(1100):
        entries.append(_Entry(k))
    # Interleaved columns are distinct even though the row spans overlap.
    var interleaved = MatrixView(
        Span(entries), 260, 2, row_stride=2, col_stride=513
    )
    var copy = interleaved
    copy[257, 1].field = 39
    assert_equal(entries[1027].field, 39)
    assert_equal(interleaved.transpose()[1, 257].field, 39)
    assert_equal(copy[256, 1].field, 1025)
    assert_equal(interleaved[257, 0].field, 514)
    # A displacement of two rows equals three columns.
    var valid = MatrixView(Span(entries), 2, 4, row_stride=6, col_stride=4)
    assert_equal(valid[1, 3].field, 18)
    with assert_raises(error=MatrixError.overlapping_elements()):
        _ = MatrixView(Span(entries), 3, 4, row_stride=6, col_stride=4)
    with assert_raises(error=MatrixError.overlapping_elements()):
        _ = MatrixView(
            Span(entries), 3, 4, offset=12, row_stride=-6, col_stride=4
        )
    with assert_raises(error=MatrixError.index_out_of_bounds()):
        _ = valid.slice(0, 0, Int.max, 2, row_step=Int.max)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = valid.slice(0, 0, -1, 2)


def _factor_data(n: Int, seed: Int) -> List[Float64]:
    var data = List[Float64]()
    var state = UInt64(20261222 + seed)
    data.append(nan[.float64]())
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(Float64(Int(state >> 58) - 32) / 8)
    data.append(inf[.float64]())
    return data^


def _check_exact_product(m: Int, k: Int, n: Int) raises:
    var left = _factor_data(m * (k + 1), m + k)
    var right = _factor_data(k * (n + 3), k + n)
    var a = MatrixView(Span(left), m, k, offset=1, row_stride=k + 1)
    var b = MatrixView(Span(right), k, n, offset=1, row_stride=n + 3)
    var expected = List[Float64]()
    for i in range(m):
        for j in range(n):
            var result = 0
            for p in range(k):
                result += Int(left[1 + i * (k + 1) + p] * 8) * Int(
                    right[1 + p * (n + 3) + j] * 8
                )
            expected.append(Float64(result) / 64)
    assert_equal(matmul_scalar(a, b), expected)
    comptime for width in [1, 2, 4, 8]:
        assert_equal(matmul[width](a, b), expected)
    # Reverse the contracted dimension in both views.
    var x = a.slice(0, max(k - 1, 0), m, k, col_step=-1)
    var y = b.slice(max(k - 1, 0), 0, k, n, row_step=-1)
    assert_equal(matmul(x, y), expected)
    var opposite = matmul(b.transpose(), a.transpose())
    for i in range(m):
        for j in range(n):
            assert_equal(opposite[j * m + i], expected[i * n + j])
    assert_true(isnan(left[0]) and isnan(right[0]))
    assert_equal(right[len(right) - 1], inf[.float64]())


def test_dense_rectangular_integer_model() raises:
    for m in range(7):
        for k in range(7):
            for n in range(12):
                _check_exact_product(m, k, n)
    for n in [15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129]:
        _check_exact_product(5, n + 2, n)
        _check_exact_product(n, 35, 17)
    _check_exact_product(67, 69, 71)


def test_dense_product_order_and_ownership() raises:
    var a: List[Float64] = [9007199254740992, 1, -9007199254740992, 1, 1, 1]
    var left = MatrixView(Span(a), 2, 3)
    var right = left.slice(1, 0, 1, 3).transpose()
    var c = matmul(left, right)
    assert_equal(matmul_scalar(left, right), c)
    assert_equal(c[0], 0)  # Real sum 1. Preserve the specified reduction order.
    assert_equal(c[1], 3)
    c[0] = 42
    assert_equal(a[0], 9007199254740992)
    a.clear()
    assert_equal(c[0], 42)
    # A fused second update retains the small product residual.
    var u: List[Float64] = [-1, 1.0000000074505806]
    var v: List[Float64] = [1, 0.9999999925494194]
    var row = MatrixView(Span(u), 1, 2)
    var col = MatrixView(Span(v), 2, 1)
    assert_equal(matmul(row, col)[0], -ldexp(Float64(1), Int32(-54)))


def test_dense_vector_tails_and_strides() raises:
    for m in [1, 3, 4, 5, 9]:
        for n in range(1, 38):
            var k = 25 + n % 19
            var left = _factor_data(m * (k + 3), m + n)
            var right = _factor_data(k * (n + 2), n + k)
            for i in range(1, len(left) - 1):
                left[i] /= 7
            for i in range(1, len(right) - 1):
                right[i] /= 11
            var a = MatrixView(Span(left), m, k, offset=1, row_stride=k + 3)
            var b = MatrixView(Span(right), k, n, offset=1, row_stride=n + 2)
            var reverse = b.slice(k - 1, 0, k, n, row_step=-1)
            var packed = b.slice(0, n - 1, k, n, col_step=-1)
            var c = matmul_scalar(a, b)
            var d = matmul_scalar(a, reverse)
            var e = matmul_scalar(a, packed)
            comptime for width in [1, 2, 4, 8]:
                var direct = matmul[width](a, b)
                var back = matmul[width](a, reverse)
                var transposed = matmul[width](a, packed)
                for i in range(m * n):
                    assert_equal(
                        bitcast[.uint64](direct[i]), bitcast[.uint64](c[i])
                    )
                    assert_equal(
                        bitcast[.uint64](back[i]), bitcast[.uint64](d[i])
                    )
                    assert_equal(
                        bitcast[.uint64](transposed[i]), bitcast[.uint64](e[i])
                    )
            assert_true(isnan(left[0]) and isnan(right[0]))
            assert_equal(left[len(left) - 1], inf[.float64]())
            assert_equal(right[len(right) - 1], inf[.float64]())


def test_dense_cancellation_across_panels() raises:
    var left = List[Float64](length=4 * 65, fill=0)
    var right = List[Float64](length=65 * 19, fill=1)
    for i in range(4):
        left[i * 65] = 9007199254740992
        left[i * 65 + 32] = 1
        left[i * 65 + 64] = -9007199254740992
    var a = MatrixView(Span(left), 4, 65)
    var b = MatrixView(Span(right), 65, 19)
    var expected = List[Float64](length=4 * 19, fill=0)
    comptime for width in [1, 2, 4, 8]:
        assert_equal(matmul[width](a, b), expected)
    right[15] = 1e300
    comptime for width in [1, 2, 4, 8]:
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = matmul[width](a, b)
    right[15] = nan[.float64]()
    var none = a.slice(0, 0, 0, 65)
    assert_equal(len(matmul[8](none, b)), 0)
    assert_equal(len(matmul_scalar(none, b)), 0)


def test_dense_product_validation() raises:
    var data: List[Float64] = [1, 2, nan[.float64](), 4]
    var a = MatrixView(Span(data), 2, 2)
    var bad = a.slice(0, 0, 1, 2)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = matmul(a, bad)
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = matmul(a, a)
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = matmul_scalar(bad, a)
    var empty = MatrixView(Span(data), Int.max, 0)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = matmul(empty, empty.transpose())
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = matmul_scalar(empty, MatrixView(Span(data), 0, 1))
    var huge: List[Float64] = [1e200]
    var x = MatrixView(Span(huge), 1, 1)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = matmul(x, x)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = matmul_scalar(x, x)
    assert_equal(huge[0], 1e200)


def _triangular_model(n: Int, upper: Bool, unit: Bool) raises:
    var storage = List[Float64](length=2 + n * (n + 3), fill=nan[.float64]())
    var rhs = List[Float64](length=n, fill=0)
    var expected = List[Float64]()
    var state = UInt64(20261222 + n)
    var a = MatrixView(Span(storage), n, n, offset=1, row_stride=n + 3)
    for i in range(n):
        expected.append(Float64((17 * i + 5) % 29 - 14) / 8)
    for i in range(n):
        for j in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            if (j > i and not upper) or (j < i and upper):
                continue
            var coeff = Float64(Int(state >> 60) - 8) / 1024
            if i == j:
                coeff = Float64(1 if unit else (-2 if i % 2 else 4))
            if i != j or not unit:
                a[i, j] = coeff
            rhs[i] += coeff * expected[j]
    var before = rhs.copy()
    var solved = triangular_solve(a, rhs, upper=upper, unit_diagonal=unit)
    assert_equal(solved, expected)
    assert_equal(rhs, before)
    for i in range(n):
        var value = solved[i] if unit else a[i, i] * solved[i]
        for j in range(n):
            if (j > i and upper) or (j < i and not upper):
                value += a[i, j] * solved[j]
        assert_equal(value, rhs[i])
    # Form a separate right side for the opposite orientation.
    var opposite = List[Float64](length=n, fill=0)
    for i in range(n):
        for j in range(n):
            if (j > i and not upper) or (j < i and upper):
                continue
            opposite[j] += (1 if unit and i == j else a[i, j]) * expected[i]
    assert_equal(
        triangular_solve(
            a.transpose(), opposite, upper=not upper, unit_diagonal=unit
        ),
        expected,
    )
    assert_true(isnan(storage[0]) and isnan(storage[len(storage) - 1]))


def test_triangular_known_solutions_and_inactive_half() raises:
    for n in range(34):
        for upper in [False, True]:
            for unit in [False, True]:
                _triangular_model(n, upper, unit)
    for n in [64, 97, 128]:
        _triangular_model(n, False, True)
        _triangular_model(n, True, False)


def test_triangular_residual_and_alias() raises:
    var coefficients: List[Float64] = [3, 0, 0, 0.2, 4.7, 0, 0.1, -0.5, -1.7]
    var a = MatrixView(Span(coefficients), 3, 3)
    var rhs: List[Float64] = [1, 2, -3]
    for upper in [False, True]:
        var v = a.transpose() if upper else a
        var x = triangular_solve(v, rhs, upper=upper)
        for i in range(3):
            var r = -rhs[i]
            var bound = abs(rhs[i])
            for j in range(3):
                r += v[i, j] * x[j]
                bound += abs(v[i, j] * x[j])
            assert_true(abs(r) <= 1e-15 * bound)
    var col = Span(coefficients)[0:3].as_imm()
    var y = triangular_solve(a.transpose(), col, upper=True)
    assert_equal(y[0], 1)
    assert_equal(y[1], 0)
    assert_equal(y[2], 0)
    assert_equal(coefficients[0], 3)


def test_triangular_pivot_classification_and_failures() raises:
    var data = List[Float64](length=25, fill=0)
    var a = MatrixView(Span(data), 5, 5)
    var rhs = List[Float64](length=5, fill=1)
    for i in range(5):
        a[i, i] = 1
    for i in range(5):
        a[i, i] = -0.0
        for upper in [False, True]:
            with assert_raises(error=MatrixError.singular_pivot(i)):
                _ = triangular_solve(a, rhs, upper=upper)
            assert_equal(
                triangular_solve(a, rhs, upper=upper, unit_diagonal=True), rhs
            )
        a[i, i] = 1
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = triangular_solve(a.slice(0, 0, 4, 5), rhs)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = triangular_solve(a, Span(rhs)[:4])
    a[4, 0] = nan[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = triangular_solve(a, rhs)
    assert_equal(triangular_solve(a, rhs, upper=True), rhs)
    a[4, 0] = 0
    var tiny = bitcast[.float64](UInt64(1))
    a[3, 3] = tiny
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = triangular_solve(a, rhs)
    assert_equal(rhs[3], 1)
    rhs[3] = tiny
    assert_equal(triangular_solve(a, rhs)[3], 1)
    rhs[1] = inf[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = triangular_solve(a, rhs)


def _lu_identity(a: MatrixView[Float64, _], factor: LUFactorization) raises:
    var n = a.rows()
    assert_equal(len(factor), n)
    var permutation = factor.permutation()
    assert_equal(len(permutation), n)
    var original = permutation.copy()
    sort(permutation)
    for i in range(n):
        assert_equal(permutation[i], i)
    assert_equal(factor.permutation(), original)
    for i in range(n):
        for j in range(n):
            var target = a[original[i], j]
            var sum = Float64(0)
            var scale = abs(target)
            for k in range(n):
                var lower = factor.lower(i, k)
                if i == k:
                    assert_equal(lower, 1)
                if i < k:
                    assert_equal(lower, 0)
                var upper = factor.upper(k, j)
                if k > j:
                    assert_equal(upper, 0)
                var v = lower * upper
                sum += v
                scale += abs(v)
            assert_true(abs(sum - target) <= 8e-15 * Float64(n) * scale)


def _lu_small(a: MatrixView[Float64, _], singular: Bool) raises:
    var factor: LUFactorization
    try:
        factor = LUFactorization(a)
    except err:
        assert_true(singular)
        if case .singular_pivot(i) = err:
            assert_true(i >= 0 and i < a.rows())
        elif case .unstable_pivot(i) = err:
            assert_true(i >= 0 and i < a.rows())
        else:
            raise err
        return
    assert_true(not singular)
    _lu_identity(a, factor)


def test_lu_exhaustive_integer_determinants() raises:
    for size in [2, 3]:
        var base = 7 if size == 2 else 3
        var count = 2401 if size == 2 else 19683
        for code in range(count):
            var values = List[Float64]()
            var digits = code
            for _ in range(size * size):
                values.append(Float64(digits % base - base // 2))
                digits //= base
            var det = Float64(0)
            if size == 2:
                det = values[0] * values[3] - values[1] * values[2]
            else:
                for i in range(3):
                    var j = (i + 1) % 3
                    var k = (i + 2) % 3
                    det += values[i] * (
                        values[j + 3] * values[k + 6]
                        - values[k + 3] * values[j + 6]
                    )
            var a = MatrixView(Span(values), size, size)
            _lu_small(a, det == 0)


def test_lu_multiple_right_sides_and_full_row_swaps() raises:
    for n in [0, 1, 2, 3, 7, 17, 32, 63]:
        var values = List[Float64](length=2 + n * (n + 1), fill=nan[.float64]())
        var data = MatrixView(Span(values), n, n, offset=1, row_stride=n + 1)
        var a = data.slice(max(0, n - 1), 0, n, n, row_step=-1)
        var state = UInt64(20261222 + n)
        for i in range(n):
            for j in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                data[i, j] = Float64(Int(state >> 58) - 32) / 4096
            data[i, i] += 1
        var lu = LUFactorization(a)
        _lu_identity(a, lu)
        var order = lu.permutation()
        for i in range(n):
            assert_equal(order[i], n - 1 - i)
        for trial in range(5):
            var x = List[Float64]()
            for i in range(n):
                x.append(Float64((3 * i + 7 * trial) % 17 - 8) / 4)
            var b = List[Float64](length=n, fill=0)
            for i in range(n):
                for j in range(n):
                    b[i] += a[i, j] * x[j]
            var original = b.copy()
            var y = lu.solve(b)
            assert_equal(b, original)
            assert_equal(len(y), n)
            for i in range(n):
                assert_true(abs(y[i] - x[i]) <= 5e-14)
                var residual = -b[i]
                var bound = abs(b[i])
                for j in range(n):
                    var term = a[i, j] * y[j]
                    residual += term
                    bound += abs(term)
                assert_true(abs(residual) <= 8e-15 * Float64(n) * bound)
        assert_true(isnan(values[0]) and isnan(values[len(values) - 1]))


def test_lu_pivot_ties_ownership_and_singularity() raises:
    var data: List[Float64] = [0, 2, 5, -4, 7, 2, 4, 0, 1]
    var a = MatrixView(Span(data), 3, 3)
    var factor = LUFactorization(a)
    _lu_identity(a, factor)
    assert_equal(factor.permutation()[0], 1)
    var copy = factor.copy()
    data.clear()
    var b: List[Float64] = [5, 2, 1]
    assert_equal(copy.solve(b), factor.solve(b))
    var dependent: List[Float64] = [1, 2, 2, 4]
    with assert_raises(error=MatrixError.singular_pivot(1)):
        _ = LUFactorization(MatrixView(Span(dependent), 2, 2))
    var proportional: List[Float64] = [3, 3, 1, 1]
    with assert_raises(error=MatrixError.unstable_pivot(1)):
        _ = LUFactorization(MatrixView(Span(proportional), 2, 2))
    var close: List[Float64] = [1, 1, 1, 1.0000000000000002]
    var near = MatrixView(Span(close), 2, 2)
    with assert_raises(error=MatrixError.unstable_pivot(1)):
        _ = LUFactorization(near)
    var strict = LUFactorization(near, pivot_tolerance=Float64(0))
    _lu_identity(near, strict)
    var scaled: List[Float64] = [1e200, 0, 0, 1e-200]
    var diag = MatrixView(Span(scaled), 2, 2)
    var factors = LUFactorization(diag)
    _lu_identity(diag, factors)


def test_lu_checked_errors_and_scales() raises:
    var data: List[Float64] = [0, 1, 2, 3]
    var a = MatrixView(Span(data), 2, 2)
    var lu = LUFactorization(a)
    with assert_raises(error=MatrixError.invalid_shape()):
        _ = LUFactorization(a.slice(0, 0, 2, 1))
    for t in [Float64(-1), Float64(1), inf[.float64](), nan[.float64]()]:
        with assert_raises(error=MatrixError.invalid_tolerance()):
            _ = LUFactorization(a, pivot_tolerance=t)
    for bad in [Int.min, -1, 2, Int.max]:
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = lu.lower(bad, 0)
        with assert_raises(error=MatrixError.index_out_of_bounds()):
            _ = lu.upper(1, bad)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = lu.solve(data)
    var bad_rhs: List[Float64] = [0, inf[.float64]()]
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = lu.solve(bad_rhs)
    data[0] = nan[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = LUFactorization(a)
    var tiny = bitcast[.float64](UInt64(1))
    var single: List[Float64] = [tiny]
    var small = LUFactorization(MatrixView(Span(single), 1, 1))
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = small.solve(Span(data)[1:2])
    assert_equal(small.solve(single)[0], 1)
    var h = Float64(1.7e308)
    var large: List[Float64] = [h, -h, h, h]
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = LUFactorization(MatrixView(Span(large), 2, 2))
    large[2] = tiny
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = LUFactorization(MatrixView(Span(large), 2, 2))


def test_multiple_rhs_strides_and_residuals() raises:
    var state = UInt64(20261222)
    for n in [0, 1, 2, 7, 17, 33]:
        var data = List[Float64](length=n * n, fill=0)
        var a = MatrixView(Span(data), n, n)
        for i in range(n):
            for j in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                a[i, j] = Float64(Int(state >> 58) - 32) / 4096
            a[i, n - 1 - i] += 1
        var f = LUFactorization(a)
        for count in [0, 1, 2, 3, 7, 8, 9, 16, 31, 65]:
            var b = List[Float64](
                length=2 + (n + 1) * count, fill=nan[.float64]()
            )
            var rhs = (
                MatrixView(Span(b), count, n, row_stride=n + 1, offset=1)
                .transpose()
                .slice(max(0, n - 1), 0, n, count, row_step=-1)
            )
            var wanted = List[Float64]()
            for _ in range(n):
                for _ in range(count):
                    state = state * 6364136223846793005 + 1442695040888963407
                    wanted.append(Float64(Int(state >> 56) - 128) / 64)
            for i in range(n):
                for col in range(count):
                    var value = Float64(0)
                    for j in range(n):
                        value += a[i, j] * wanted[j * count + col]
                    rhs[i, col] = value
            var before = b.copy()
            var result = f.solve_many(rhs)
            comptime for w in [2, 4, 8]:
                var batch = f.solve_many[w](rhs)
                assert_equal(len(batch), len(result))
                for k in range(len(batch)):
                    assert_equal(
                        bitcast[.uint64](batch[k]), bitcast[.uint64](result[k])
                    )
            assert_equal(len(result), n * count)
            for col in range(count):
                var single = List[Float64]()
                for i in range(n):
                    single.append(rhs[i, col])
                var x = f.solve(single)
                for i in range(n):
                    assert_equal(
                        bitcast[.uint64](result[i * count + col]),
                        bitcast[.uint64](x[i]),
                    )
                    assert_true(abs(x[i] - wanted[i * count + col]) <= 5e-14)
                    var residual = -single[i]
                    var scale = abs(single[i])
                    for j in range(n):
                        var term = a[i, j] * result[j * count + col]
                        residual += term
                        scale += abs(term)
                    assert_true(abs(residual) <= 8e-15 * Float64(n) * scale)
            for i in range(len(b)):
                assert_equal(
                    bitcast[.uint64](b[i]), bitcast[.uint64](before[i])
                )


def test_multiple_rhs_rejection_and_reuse() raises:
    var data: List[Float64] = [1, 0, 0, 0.5]
    var f = LUFactorization(MatrixView(Span(data), 2, 2))
    var b = List[Float64](length=18, fill=1)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = f.solve_many(MatrixView(Span(b), 3, 6))
    b[17] = inf[.float64]()
    with assert_raises(error=MatrixError.nonfinite_input()):
        _ = f.solve_many(MatrixView(Span(b), 2, 9))
    b[17] = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = f.solve_many(MatrixView(Span(b), 2, 9))
    b[12] = b[17]
    comptime for w in [2, 4, 8]:
        with assert_raises(error=MatrixError.arithmetic_failure()):
            _ = f.solve_many[w](MatrixView(Span(b), 2, 9))
    b[12] = 1
    b[17] = 3
    var x = f.solve_many(MatrixView(Span(b), 2, 9))
    x[0] = 23
    assert_equal(b[0], Float64(1))
    assert_equal(x[17], Float64(6))
    var empty = List[Float64]()
    var g = LUFactorization(MatrixView(Span(empty), 0, 0))
    assert_equal(len(g.solve_many(MatrixView(Span(empty), 0, Int.max))), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
