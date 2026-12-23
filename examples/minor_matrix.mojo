from datastructures import MatrixView, MinorMatrixView


def main() raises:
    var data = Array[Int64, 12](fill_with=lambda i: Int64(i))
    var matrix = MatrixView(Span(data), 3, 4)
    var minor = MinorMatrixView[3, 4, drop_row=1, drop_col=2](matrix)
    minor[1, 1] = 50
    print(minor.read(0, 0), minor.read(1, 1))
