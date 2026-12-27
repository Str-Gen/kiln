from datastructures import Histogram, HistogramAxis


def main() raises:
    var x = HistogramAxis(4, 0, 4)
    var y = HistogramAxis(2, -1, 1, underflow=False)
    var cube = Histogram[3]([x, y, x])
    _ = cube.fill([1.5, 0.5, 2.0], 7)
    _ = cube.fill([-2, 0.25, 4])
    print(cube.shape())
    print(cube.at([1, 1, 2]), cube.at([-1, 1, 4]))
    print(cube.fill([0, -2, 0]))
