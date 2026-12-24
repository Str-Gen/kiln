"""Deterministic, exactly representable array and matrix workloads."""

from std.collections import Array, ImmSpan
from datastructures import CSRMatrix, MatrixView, SparseEntry, TensorView


def coordinates(n: Int) -> Array[List[Int], 3]:
    var x = List[Int](capacity=n)
    var y = List[Int](capacity=n)
    var z = List[Int](capacity=n)
    for i in range(n):
        x.append((17 * i + 2) % 3)
        y.append((13 * i + 1) % 5)
        z.append((97 * i + 4) % n)
    return [x^, y^, z^]


def tensor_data(n: Int, mode: Int) -> List[Float64]:
    var size = 3 * n * 8 if mode == 2 else 15 * (n + 3)
    var data = List[Float64](capacity=size + 2)
    for j in range(size + 2):
        data.append(Float64(1 + j % 1021))
    return data^


def tensor(
    data: ImmSpan[Float64, _], n: Int, mode: Int
) raises -> TensorView[Float64, 3, data.origin]:
    if mode == 2:
        var b = TensorView[Float64, 3, _](data, [3, n, 5], padding=3, offset=1)
        return b.permuted([0, 2, 1])
    var a = TensorView[Float64, 3, _](data, [3, 5, n], padding=3, offset=1)
    if mode == 1:
        return a.slice([0, 0, 1], [3, 5, (n + 1) // 3], [1, 1, 3])
    return a^


def left(n: Int) raises -> CSRMatrix:
    var entries = List[SparseEntry]()
    for i in range(11):
        for k in range(17):
            if i != 3 and (k + 2 * i + n) % 3 == 0:
                entries.append(
                    SparseEntry(i, k, Float64((5 * k + i + n) % 11 - 5))
                )
    return CSRMatrix(11, 17, entries)


def right(n: Int, mode: Int) raises -> CSRMatrix:
    var entries = List[SparseEntry]()
    for k in range(17):
        for j in range(n):
            var active = mode == 0 or (mode == 1 and (7 * j + 5 * k) % 11 < 4)
            if mode == 2:
                active = (
                    j == 0 or j == n - 1 or (j + 7 * k) % max(1, n // 3) == 0
                )
            if active:
                entries.append(
                    SparseEntry(k, j, Float64((3 * j + 7 * k + n) % 17 - 8))
                )
    return CSRMatrix(17, n, entries)


def dense_data(n: Int, mode: Int) -> List[Float64]:
    var pitch = n + 3 if mode == 0 else 2 * n + 3 if mode == 1 else 20
    var data = List[Float64](
        length=1 + pitch * (n if mode == 2 else 17), fill=-1
    )
    for k in range(17):
        for j in range(n):
            var pos = j * pitch + k if mode == 2 else k * pitch + j * (1 + mode)
            data[pos + 1] = Float64((3 * j + 7 * k + n) % 17 - 8)
    return data^


def rhs(
    data: ImmSpan[Float64, _], n: Int, mode: Int
) raises -> MatrixView[Float64, data.origin]:
    if mode == 2:
        return MatrixView(data, n, 17, offset=1, row_stride=20).transpose()
    return MatrixView(
        data,
        17,
        n,
        offset=1,
        row_stride=n * (mode + 1) + 3,
        col_stride=mode + 1,
    )
