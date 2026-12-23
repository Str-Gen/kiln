from datastructures import FaureSequence


def main() raises:
    var e = FaureSequence[3]()
    for _ in range(4):
        var point = e.next_point()
        print(point[0], point[1], point[2])
