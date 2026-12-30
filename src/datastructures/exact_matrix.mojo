"""Exact minors of small fixed integer matrices by column subsets."""

from std.bit import count_trailing_zeros, pop_count
from std.builtin.rebind import rebind, rebind_var
from std.collections import Array
from .big_integer import BigInt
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
