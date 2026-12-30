"""Compare sparse substitution with a separately packed triangle."""

from datastructures import TriangularMatrix, CSRMatrix, SparseEntry


def system[
    upper: Bool, unit: Bool
](n: Int) raises -> Tuple[CSRMatrix, TriangularMatrix[upper, unit]]:
    var entries = List[SparseEntry]()
    var packed = TriangularMatrix[upper, unit](n)
    for i in range(n):
        for j in range(n):
            if (i < j if upper else i > j) and (i * 37 + j * 19 + n) % 7 < 3:
                var value = Float64((i * 3 + j * 5) % 9 - 4) / 32
                entries.append(SparseEntry(i, j, value))
                packed.set(i, j, value)
        comptime if unit:
            if i % 2:
                entries.append(SparseEntry(i, i, 1))
        else:
            var pivot = Float64(-2 if i % 2 else 4)
            entries.append(SparseEntry(i, i, pivot))
            packed.set(i, i, pivot)
    return CSRMatrix(n, n, entries), packed^


def planted[
    upper: Bool, unit: Bool, //
](
    packed: TriangularMatrix[upper, unit],
    columns: Int = 1,
    transpose: Bool = False,
) raises -> Tuple[List[Float64], List[Float64]]:
    var n = packed.order()
    var x = List[Float64](capacity=n * columns)
    var b = List[Float64](length=n * columns, fill=0)
    for i in range(n * columns):
        x.append(Float64((17 * i + 9) % 29 - 14))
    for i in range(n):
        for j in range(n):
            var coeff = packed[j, i] if transpose else packed[i, j]
            for k in range(columns):
                b[i * columns + k] += coeff * x[j * columns + k]
    return x^, b^
