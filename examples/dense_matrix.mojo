"""Use a transposed window without copying the underlying samples."""

from datastructures import triangular_solve, matmul, matmul_scalar, MatrixView


def main() raises:
    var values: List[Int] = [10, 20, 30, -1, 40, 50, 60, -1]
    var rows = MatrixView(Span(values), 2, 3, row_stride=4)
    var columns = rows.transpose()
    print(columns[1, 0], columns[1, 1])  # 20 50
    var reversed_rows = rows.slice(1, 0, 2, 2, row_step=-1, col_step=2)
    reversed_rows[0, 1] = 99
    print(rows[1, 2], values[7])  # 99 and the untouched padding.
    var samples: List[Float64] = [1, 2, 3, 4, 5, 6]
    var a = MatrixView(Span(samples), 2, 3)
    # Return an independent row-major 2 by 2 Gram matrix.
    var gram = matmul(a, a.transpose())
    print(gram, matmul_scalar(a, a.transpose()) == gram)
    # The upper triangle and stored diagonal are unused.
    var lower: List[Float64] = [0, 0, 0, 2, 0, 0, 3, -1, 0]
    var rhs: List[Float64] = [1, 4, 4]
    print(
        triangular_solve(MatrixView(Span(lower), 3, 3), rhs, unit_diagonal=True)
    )  # [1,2,3]
