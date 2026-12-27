from datastructures import BandedMatrix


def main() raises:
    var a = BandedMatrix(2, 3, 0, 1)
    a.set(0, 0, 2)
    a.set(1, 2, 3)
    var x: List[Float64] = [4, 5]
    print(a.transpose_matvec[4](x))
