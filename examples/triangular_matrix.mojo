from datastructures import TriangularMatrix


def main() raises:
    var a = TriangularMatrix[True, True](3)
    a.set(0, 2, -1)
    print(a.stored_count(), a[0, 2], a[1, 1], a[2, 0])
