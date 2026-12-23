from datastructures import FixedVectorView, assign_swizzle


def main() raises:
    var data: Array[Int, 3] = [10, 20, 30]
    var view = FixedVectorView(data)
    assign_swizzle[2, 0, 1](view)
    print(view.read(0), view.read(1), view.read(2))
