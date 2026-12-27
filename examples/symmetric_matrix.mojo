from datastructures import SymmetricMatrix


def main() raises:
    var a = SymmetricMatrix[False](3)
    a.set(0, 2, 7)
    a.set(1, 1, 2)
    print(a[2, 0], a.stored_count())
    print(a.to_dense())
