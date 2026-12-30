"""Extract a labeled plane and update a column through its nested view."""

from datastructures import IndexedTensorView, MultiArray


def main() raises:
    var cube = MultiArray[Int, 3]([2, 4, 5], fill=0)
    var world = IndexedTensorView(cube.view(), [-1, 10, 20])
    var plane = world.fixed(0, 0)
    var col = plane.fixed(1, 23).slice([13], [2], [-2])
    col[0] = 7
    col[1] = 9
    print(cube[1, 3, 3], cube[1, 1, 3])
