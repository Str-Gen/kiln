from datastructures import ArrayMatrixView, small_inverse


def main() raises:
    var matrix: Array[Array[Float64, 2], 2] = [[4, 7], [2, 6]]
    var inverse = small_inverse(ArrayMatrixView(matrix))
    print(inverse[0][0], inverse[0][1])
    print(inverse[1][0], inverse[1][1])
