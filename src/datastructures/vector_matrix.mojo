"""Fixed-shape row and column vector transformations."""

from std.collections import Array, Span
from std.math import isfinite
from .fixed_vector import VectorRead


trait MatrixRead:
    """Positive compile-time dimensions with checked value coordinate reads."""

    comptime Element: Copyable & Deinitable
    comptime rows: Int
    comptime cols: Int

    def read(self, row: Int, col: Int) raises -> Self.Element:
        ...


struct ArrayMatrixView[
    mut: Bool,
    //,
    T: Copyable & Deinitable,
    row_count: Int,
    col_count: Int,
    origin: Origin[mut=mut],
](ImplicitlyCopyable, MatrixRead):
    """Borrow a rectangular nested Array, preserving origin and mutability."""

    comptime Element = Self.T
    comptime rows = Self.row_count
    comptime cols = Self.col_count

    var _data: Span[Array[Self.T, Self.col_count], Self.origin]

    def __init__(
        out self,
        ref[Self.origin] data: Array[
            Array[Self.T, Self.col_count], Self.row_count
        ],
    ):
        """Borrow in O(1); require both dimensions positive at compile time."""
        comptime assert Self.row_count > 0 and Self.col_count > 0
        self._data = Span(data)

    def __getitem__(self, row: Int, col: Int) raises -> ref[Self.origin] Self.T:
        """Access a coordinate in O(1), writable for mutable storage."""
        if row < 0 or row >= Self.row_count or col < 0 or col >= Self.col_count:
            raise Error("matrix coordinate out of bounds")
        return self._data[row][col]

    def read(self, row: Int, col: Int) raises -> Self.T:
        """Copy a coordinate, rejecting invalid indices."""
        return self[row, col].copy()


trait DotProductPolicy:
    """Ordered accumulation of pairwise products from a zero accumulator."""

    comptime Input: Copyable & Deinitable
    comptime Output: Movable & Deinitable

    @staticmethod
    def zero() -> Self.Output:
        ...

    @staticmethod
    def accumulate(
        var total: Self.Output, a: Self.Input, b: Self.Input
    ) raises -> Self.Output:
        ...


struct ExactInt64Dot(DotProductPolicy):
    """Signed 64-bit inputs and checked signed-128-bit accumulated sums."""

    comptime Input = Int64
    comptime Output = SIMD[DType.int128, 1]

    @staticmethod
    def zero() -> Self.Output:
        return 0

    @staticmethod
    def accumulate(
        var total: Self.Output, a: Int64, b: Int64
    ) raises -> Self.Output:
        var term = Self.Output(a) * Self.Output(b)
        if (term > 0 and total > Self.Output.max - term) or (
            term < 0 and total < Self.Output.min - term
        ):
            raise Error("dot product accumulation overflow")
        return total + term


struct CheckedFloat64Dot(DotProductPolicy):
    """Finite Float64 inputs, products and ordered partial sums."""

    comptime Input = Float64
    comptime Output = Float64

    @staticmethod
    def zero() -> Float64:
        return 0

    @staticmethod
    def accumulate(
        var total: Float64, a: Float64, b: Float64
    ) raises -> Float64:
        if not (isfinite(total) and isfinite(a) and isfinite(b)):
            raise Error("nonfinite dot product input")
        var term = a * b
        var result = total + term
        if not (isfinite(term) and isfinite(result)):
            raise Error("dot product overflow")
        return result


def matrix_vector_product[
    M: MatrixRead, V: VectorRead, //, Policy: DotProductPolicy = ExactInt64Dot
](matrix: M, vector: V) raises -> Array[Policy.Output, M.rows]:
    """Multiply a fixed matrix by a column vector with matching shape.

    O(rows*cols) ordered products and additions, O(rows) result storage and
    one accumulator per output. Propagate source and arithmetic errors.
    No mutations, retained references or architecture-specific dispatch.
    """
    comptime assert M.rows > 0 and M.cols > 0 and M.cols == V.dimension
    comptime assert M.Element == Policy.Input and V.Element == Policy.Input

    def row(i: Int) raises {imm matrix, imm vector} -> Policy.Output:
        var total = Policy.zero()
        for j in range(M.cols):
            var a = matrix.read(i, j)
            var b = vector.read(j)
            total = Policy.accumulate(
                total^, rebind[Policy.Input](a), rebind[Policy.Input](b)
            )
        return total^

    return Array[Policy.Output, M.rows](fill_with=row)


def vector_matrix_product[
    V: VectorRead, M: MatrixRead, //, Policy: DotProductPolicy = ExactInt64Dot
](vector: V, matrix: M) raises -> Array[Policy.Output, M.cols]:
    """Multiply a row vector by a fixed matrix with matching shape.

    O(rows*cols) ordered products and additions, O(cols) result storage and
    one accumulator per output. Propagate source and arithmetic errors.
    No mutations or retained references.
    """
    comptime assert M.rows > 0 and M.cols > 0 and M.rows == V.dimension
    comptime assert M.Element == Policy.Input and V.Element == Policy.Input

    def col(j: Int) raises {imm matrix, imm vector} -> Policy.Output:
        var total = Policy.zero()
        for i in range(M.rows):
            var a = vector.read(i)
            var b = matrix.read(i, j)
            total = Policy.accumulate(
                total^, rebind[Policy.Input](a), rebind[Policy.Input](b)
            )
        return total^

    return Array[Policy.Output, M.cols](fill_with=col)
