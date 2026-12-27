from datastructures import MultiArray, MatrixView, tensor_times_matrix


def main() raises:
    var a = MultiArray[Float64, 2]([2, 3], fill=1)
    var data: List[Float64] = [1, 2, 3, -1, 1, 0]
    var matrix = MatrixView(Span(data), 2, 3)
    var y = tensor_times_matrix(a.view(), 1, matrix)
    print(y.storage())
