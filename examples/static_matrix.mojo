from datastructures import StaticMatrixView


def main() raises:
    var data = Array[Int64, 10](fill_with=lambda i: Int64(i))
    var view = StaticMatrixView[2, 3, row_stride=5, offset=1](data)
    view[1, 2] = 99
    print(view.read(0, 0), view.read(1, 2))
