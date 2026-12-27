from datastructures import StreamingDensity


def main() raises:
    var hist = StreamingDensity(5, 4)
    for x in [0, 1, 2, 3, 4, -1, 0, 1, 6]:
        hist.update(Float64(x))
    for i in range(len(hist)):
        var edge, mass = hist.bin(i)
        print(edge, mass)
