from datastructures import (
    ArrayMatrixView,
    FixedVectorView,
    matrix_vector_product,
    vector_matrix_product,
)


def main() raises:
    var matrix: Array[Array[Int64, 3], 2] = [[1, 2, 3], [4, 5, 6]]
    var column: Array[Int64, 3] = [7, 8, 9]
    var row: Array[Int64, 2] = [-1, 2]
    var right = matrix_vector_product(
        ArrayMatrixView(matrix), FixedVectorView(column)
    )
    var left = vector_matrix_product(
        FixedVectorView(row), ArrayMatrixView(matrix)
    )
    print(right[0], right[1])
    print(left[0], left[1], left[2])
