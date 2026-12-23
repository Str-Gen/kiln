from datastructures import SobolSequence


def main() raises:
    var points = SobolSequence[2, 16]()
    for _ in range(4):
        var point = points.next_point()
        print(point[0], point[1])
