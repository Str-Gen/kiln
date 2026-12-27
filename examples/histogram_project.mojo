from datastructures import Histogram, HistogramAxis, project_histogram


def main() raises:
    var a = HistogramAxis(4, 0, 4)
    var h = Histogram[3]([a, a, a])
    _ = h.fill([1, 2, 3], 2)
    _ = h.fill([1, -3, 3], 5)
    var axes: Array[Int, 2] = [2, 0]
    var plane = project_histogram[4](h, axes)
    print(plane.at([3, 1]))
