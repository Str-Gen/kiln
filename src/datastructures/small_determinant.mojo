"""Checked fixed small determinants via the permutation expansion."""

from std.math import isfinite
from .vector_matrix import MatrixRead

comptime _Wide = SIMD[DType.int128, 1]
comptime _Unsigned = SIMD[DType.uint128, 1]


trait DeterminantPolicy:
    """Arithmetic for ordered signed sums of coordinate products."""

    comptime Input: Copyable & Deinitable
    comptime Value: Copyable & Deinitable

    @staticmethod
    def zero() -> Self.Value:
        ...

    @staticmethod
    def one() -> Self.Value:
        ...

    @staticmethod
    def multiply(left: Self.Value, right: Self.Input) raises -> Self.Value:
        ...

    @staticmethod
    def accumulate(
        total: Self.Value, term: Self.Value, subtract: Bool
    ) raises -> Self.Value:
        ...


struct ExactInt64Determinant(DeterminantPolicy):
    """Signed-64-bit coordinates and checked signed-128-bit arithmetic."""

    comptime Input = Int64
    comptime Value = _Wide

    @staticmethod
    def zero() -> _Wide:
        return 0

    @staticmethod
    def one() -> _Wide:
        return 1

    @staticmethod
    def multiply(left: _Wide, right: Int64) raises -> _Wide:
        # A product of two signed-64-bit values always fits signed 128 bits.
        if _Wide(Int64.min) <= left <= _Wide(Int64.max):
            return left * _Wide(right)
        var negative = (left < 0) != (right < 0)
        var u = _Unsigned(left)
        var v = _Unsigned(_Wide(right))
        if left < 0:
            u = _Unsigned(0) - u
        if right < 0:
            v = _Unsigned(0) - v
        if u == 0 or v == 0:
            return 0
        var limit = _Unsigned(_Wide.max) + _Unsigned(negative)
        if u > limit // v:
            raise Error("determinant product overflow")
        var product = u * v
        return _Wide(_Unsigned(0) - product if negative else product)

    @staticmethod
    def accumulate(total: _Wide, term: _Wide, subtract: Bool) raises -> _Wide:
        if subtract:
            if (term > 0 and total < _Wide.min + term) or (
                term < 0 and total > _Wide.max + term
            ):
                raise Error("determinant accumulation overflow")
            return total - term
        if (term > 0 and total > _Wide.max - term) or (
            term < 0 and total < _Wide.min - term
        ):
            raise Error("determinant accumulation overflow")
        return total + term


struct CheckedFloat64Determinant(DeterminantPolicy):
    """Finite Float64 coordinates and checked rounded arithmetic."""

    comptime Input = Float64
    comptime Value = Float64

    @staticmethod
    def zero() -> Float64:
        return 0

    @staticmethod
    def one() -> Float64:
        return 1

    @staticmethod
    def multiply(left: Float64, right: Float64) raises -> Float64:
        if not (isfinite(left) and isfinite(right)):
            raise Error("nonfinite determinant input")
        var value = left * right
        if not isfinite(value):
            raise Error("determinant product overflow")
        return value

    @staticmethod
    def accumulate(
        total: Float64, term: Float64, subtract: Bool
    ) raises -> Float64:
        var result = total - term if subtract else total + term
        if not isfinite(result):
            raise Error("determinant accumulation overflow")
        return result


@inline(.always)
def _expand[
    n: Int, P: DeterminantPolicy, row: Int, negative: Bool
](
    data: Array[P.Input, n * n],
    mut columns: Array[Int, n],
    term: P.Value,
    mut total: P.Value,
) raises:
    comptime if row == n:
        total = P.accumulate(total, term, negative)
    else:
        comptime for i in range(row, n):
            var old = columns[row]
            columns[row] = columns[i]
            columns[i] = old
            var next_term = P.multiply(term, data[row * n + columns[row]])
            _expand[n, P, row + 1, negative != (i != row)](
                data, columns, next_term, total
            )
            columns[i] = columns[row]
            columns[row] = old


def small_determinant[
    M: MatrixRead, //, Policy: DeterminantPolicy = ExactInt64Determinant
](matrix: M) raises -> Policy.Value:
    """Return the determinant of a fixed square matrix of size one to four.

    Read each coordinate once, enumerate signed permutation terms, and check
    all intermediate policy arithmetic. A singular matrix returns zero in
    exact arithmetic. O(n! + n*n) operations, O(n*n+n) fixed scratch. No
    input mutations or references retained. Propagate source/policy errors.
    """
    comptime assert M.rows == M.cols and 1 <= M.rows <= 4
    comptime assert M.Element == Policy.Input
    comptime n = M.rows
    var data = Array[Policy.Input, n * n](
        fill_with=lambda (i: Int) raises {imm matrix}: rebind[Policy.Input](
            matrix.read(i // n, i % n)
        ).copy()
    )
    var columns = Array[Int, n](fill_with=lambda i: i)
    var total = Policy.zero()
    _expand[n, Policy, 0, False](data, columns, Policy.one(), total)
    return total^
