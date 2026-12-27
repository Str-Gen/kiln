from datastructures import BandedMatrix


def main() raises:
    var a = BandedMatrix(3, 5, 1, 2)
    a.set(1, 3, 7)
    var b = a.transpose()
    print(len(a.band_row(1)), b[3, 1])
