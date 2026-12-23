"""Checked Gauss-Jordan inversion of fixed small Float64 matrices."""

from std.math import isfinite
from .vector_matrix import MatrixRead


def small_inverse[
    M: MatrixRead
](
    matrix: M,
    relative_pivot_tolerance: Float64 = 0,
) raises -> Array[
    Array[Float64, M.rows], M.rows
]:
    """Return a fixed owned inverse for a square Float64 matrix of size 1–4.

    Use scaled partial pivoting, rejecting a zero pivot or a scaled pivot at
    or below the caller's positive relative tolerance. Require finite inputs,
    tolerance in [0,1), and finite arithmetic intermediates. O(n^3) arithmetic,
    O(n^2) fixed scratch/output. No input mutation or retained references.
    """
    comptime assert M.rows == M.cols and 1 <= M.rows <= 4
    comptime assert M.Element == Float64
    comptime n = M.rows
    comptime width = 2 * n
    if (
        not isfinite(relative_pivot_tolerance)
        or relative_pivot_tolerance < 0
        or relative_pivot_tolerance >= 1
    ):
        raise Error("invalid inverse pivot tolerance")
    var augmented = Array[Float64, n * width](fill=0)
    var scale = Array[Float64, n](fill=0)
    for i in range(n):
        for j in range(n):
            var value = rebind[Float64](matrix.read(i, j))
            if not isfinite(value):
                raise Error("nonfinite matrix coordinate")
            augmented[i * width + j] = value
            scale[i] = max(scale[i], abs(value))
        if scale[i] == 0:
            raise Error("singular zero row")
        augmented[i * width + n + i] = 1
    for col in range(n):
        var pivot_row = col
        var best_ratio = Float64(-1)
        var best_magnitude = Float64(0)
        for i in range(col, n):
            var magnitude = abs(augmented[i * width + col])
            var ratio = magnitude / scale[i]
            if ratio > best_ratio or (
                ratio == best_ratio and magnitude > best_magnitude
            ):
                pivot_row = i
                best_ratio = ratio
                best_magnitude = magnitude
        if best_magnitude == 0 or (
            relative_pivot_tolerance > 0
            and best_ratio <= relative_pivot_tolerance
        ):
            raise Error("singular or near-singular pivot")
        if pivot_row != col:
            for j in range(width):
                var old = augmented[col * width + j]
                augmented[col * width + j] = augmented[pivot_row * width + j]
                augmented[pivot_row * width + j] = old
            var old_scale = scale[col]
            scale[col] = scale[pivot_row]
            scale[pivot_row] = old_scale
        var pivot = augmented[col * width + col]
        for j in range(width):
            var value = augmented[col * width + j] / pivot
            if not isfinite(value):
                raise Error("inverse pivot normalization overflow")
            augmented[col * width + j] = value
        for i in range(n):
            if i == col:
                continue
            var factor = augmented[i * width + col]
            if factor == 0:
                continue
            for j in range(width):
                if j == col:
                    continue
                var term = factor * augmented[col * width + j]
                var value = augmented[i * width + j] - term
                if not (isfinite(term) and isfinite(value)):
                    raise Error("inverse elimination overflow")
                augmented[i * width + j] = value
            augmented[i * width + col] = 0
    var result = Array[Array[Float64, n], n](fill=Array[Float64, n](fill=0))
    for i in range(n):
        for j in range(n):
            result[i][j] = augmented[i * width + n + j]
    return result^
