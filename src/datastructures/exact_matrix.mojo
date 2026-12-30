"""Exact minors of small fixed integer matrices by column subsets."""

from std.bit import count_trailing_zeros, pop_count
from std.builtin.rebind import rebind, rebind_var
from std.collections import Array
from .big_integer import BigInt
from .big_rational import BigRational
from .vector_matrix import MatrixRead


def _check_exact[M: MatrixRead]():
    comptime assert (
        M.rows == M.cols and 1 <= M.rows <= 8
    ), "expected square size 1 through 8"
    comptime assert (
        M.Element == Int
        or M.Element == Int64
        or M.Element == UInt64
        or M.Element == BigInt
    ), "exact matrix requires Int, Int64, UInt64 or BigInt"


def _entry[M: MatrixRead](matrix: M, i: Int, j: Int) raises -> BigInt:
    comptime if M.Element == BigInt:
        return rebind_var[BigInt](matrix.read(i, j))
    elif M.Element == UInt64:
        return BigInt.from_unsigned(rebind[UInt64](matrix.read(i, j)))
    elif M.Element == Int64:
        return BigInt(Int(rebind[Int64](matrix.read(i, j))))
    elif M.Element == Int:
        return BigInt(rebind[Int](matrix.read(i, j)))
    else:
        # Keep unsupported input diagnostics on the public constraint.
        _check_exact[M]()
        return BigInt()


def _read_square[
    M: MatrixRead, //, n: Int
](matrix: M, row: Int = 0, col: Int = 0) raises -> Array[BigInt, n * n]:
    comptime assert n == M.rows or n == M.rows - 1

    def get(k: Int) raises {imm matrix, row, col} -> BigInt:
        var i = k // n
        var j = k % n
        comptime if n < M.rows:
            i += Int(i >= row)
            j += Int(j >= col)
        return _entry(matrix, i, j)

    return Array[BigInt, n * n](fill_with=get)


def _prefixes[n: Int](data: Array[BigInt, n * n]) -> Array[BigInt, 1 << n]:
    # D[S] uses the first |S| rows and the selected columns in order.
    # Expanding the last row gives smaller masks, already computed.
    var d = Array[BigInt, 1 << n](fill=BigInt())
    d[0] = BigInt(1)
    for mask in range(1, 1 << n):
        var row = Int(pop_count(UInt64(mask))) - 1
        var negative = Bool(row & 1)
        var pending = mask
        var sum = BigInt()
        while pending:
            var col = Int(count_trailing_zeros(UInt64(pending)))
            var prev = mask ^ (1 << col)
            if Bool(data[row * n + col]) and Bool(d[prev]):
                var term = data[row * n + col] * d[prev]
                sum = sum - term if negative else sum + term
            negative = not negative
            pending &= pending - 1
        d[mask] = sum^
    return d^


def exact_determinant[M: MatrixRead](matrix: M) raises -> BigInt:
    """Return the exact determinant of a square integer matrix, size 1–8.

    Accept Int, Int64, UInt64 or BigInt. Read each cell once in row
    order, propagating errors. No mutation or retained references.
    Singular matrices return zero. O(n*2^n) integer operations and
    O(n*n+2^n) integer storage. See docs/exact-matrix.md for bit costs.
    """
    _check_exact[M]()
    var data = _read_square[M.rows](matrix)
    var d = _prefixes[M.rows](data)
    return d[(1 << M.rows) - 1].copy()


def exact_minor[M: MatrixRead](matrix: M, row: Int, col: Int) raises -> BigInt:
    """Return the determinant after omitting a zero-based row and column.

    Require the same shape and types as exact_determinant. Validate
    indices first. Read only retained cells once in row order. For
    size one return the empty determinant 1. No input mutation. Return
    an owned integer or propagate read errors. Same bounds at size n-1.
    """
    _check_exact[M]()
    if row < 0 or row >= M.rows or col < 0 or col >= M.cols:
        raise Error("minor coordinate out of bounds")
    comptime if M.rows == 1:
        return BigInt(1)
    else:
        comptime k = M.rows - 1
        var data = _read_square[k](matrix, row, col)
        var d = _prefixes[k](data)
        return d[(1 << k) - 1].copy()


def exact_cofactor[
    M: MatrixRead
](matrix: M, row: Int, col: Int) raises -> BigInt:
    """Return the chosen minor times (-1)^(row+col).

    Same input, ownership, read order, errors and cost as exact_minor.
    The sole cofactor of a 1-by-1 matrix is 1, including at zero.
    """
    var d = exact_minor(matrix, row, col)
    if (row + col) & 1:
        return -d
    return d^


def _add_term(mut total: BigInt, left: BigInt, right: BigInt, negative: Bool):
    if right:
        var term = left * right
        total = total - term if negative else total + term


def _cofactors[
    n: Int, transpose: Bool
](data: Array[BigInt, n * n], prefix: Array[BigInt, 1 << n]) -> Array[
    Array[BigInt, n], n
]:
    # The derivative with respect to a cell is its signed cofactor.
    # Propagate each D[mask] coefficient to its predecessors and cells.
    var result = Array[Array[BigInt, n], n](
        fill=Array[BigInt, n](fill=BigInt())
    )
    var tail = Array[BigInt, 1 << n](fill=BigInt())
    tail[(1 << n) - 1] = BigInt(1)
    for mask in range((1 << n) - 1, 0, -1):
        if not tail[mask]:
            continue
        var weight = BigInt()
        swap(weight, tail[mask])
        var row = Int(pop_count(UInt64(mask))) - 1
        var negative = Bool(row & 1)
        var pending = mask
        while pending:
            var col = Int(count_trailing_zeros(UInt64(pending)))
            var prev = mask ^ (1 << col)
            # Even a zero cell can have a nonzero cofactor.
            comptime if transpose:
                _add_term(result[col][row], weight, prefix[prev], negative)
            else:
                _add_term(result[row][col], weight, prefix[prev], negative)
            if prev:
                _add_term(tail[prev], weight, data[row * n + col], negative)
            negative = not negative
            pending &= pending - 1
    return result^


def exact_cofactors[
    M: MatrixRead
](matrix: M) raises -> Array[Array[BigInt, M.rows], M.rows]:
    """Own all signed cofactors in row order, including for singular inputs.

    Same shape, types and errors as exact_determinant. Read each cell
    once in row order without mutation. Size one returns [[1]].
    O(n*2^n) integer operations and O(n*n+2^n) stored integers.
    """
    _check_exact[M]()
    var data = _read_square[M.rows](matrix)
    var d = _prefixes[M.rows](data)
    return _cofactors[M.rows, False](data, d)


def exact_adjugate_and_determinant[
    M: MatrixRead
](matrix: M) raises -> Tuple[Array[Array[BigInt, M.rows], M.rows], BigInt]:
    """Own the transposed cofactor table and determinant of one snapshot.

    Read once in row order as for exact_determinant, with the same
    shape, types and errors. No mutation. Return singular results too.
    At size one return [[1]] and the sole cell. O(n*2^n) integer
    operations and O(n*n+2^n) stored integers.
    """
    _check_exact[M]()
    var data = _read_square[M.rows](matrix)
    var d = _prefixes[M.rows](data)
    var adj = _cofactors[M.rows, True](data, d)
    var det = BigInt()
    swap(det, d[(1 << M.rows) - 1])
    return adj^, det^


def exact_adjugate[
    M: MatrixRead
](matrix: M) raises -> Array[Array[BigInt, M.rows], M.rows]:
    """Own just the adjugate, with exact_adjugate_and_determinant's contract."""
    var adj, _ = exact_adjugate_and_determinant(matrix)
    return adj^


def exact_inverse[
    M: MatrixRead
](matrix: M) raises -> Array[Array[BigRational, M.rows], M.rows]:
    """Own the reduced rational inverse of a nonsingular integer matrix.

    Same shape, types and read contract as exact_determinant. Reject
    exactly zero determinants after reading the matrix once. Size one
    gives the reciprocal. No input mutation. O(n*2^n) integer operations,
    n*n rational reductions and O(n*n+2^n) stored integers.
    """
    _check_exact[M]()
    comptime n = M.rows
    var data = _read_square[n](matrix)
    var d = _prefixes[n](data)
    if not d[(1 << n) - 1]:
        raise Error("singular integer matrix")
    var adj = _cofactors[n, True](data, d)
    ref det = d[(1 << n) - 1]

    def row(i: Int) raises {mut adj, imm det} -> Array[BigRational, n]:
        def cell(j: Int) raises {i, mut adj, imm det} -> BigRational:
            var num = BigInt()
            swap(num, adj[i][j])
            return BigRational(num^, det.copy())

        return Array[BigRational, n](fill_with=cell)

    return Array[Array[BigRational, n], n](fill_with=row)
