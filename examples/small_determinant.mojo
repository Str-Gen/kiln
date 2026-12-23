from datastructures import ArrayMatrixView, small_determinant


def main() raises:
    var data: Array[Array[Int64, 2], 2] = [[2, 3], [4, 5]]
    print(small_determinant(ArrayMatrixView(data)))
