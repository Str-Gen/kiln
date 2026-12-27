from datastructures import PSquareCDF


def main() raises:
    var cdf = PSquareCDF(8)
    for i in range(128):
        cdf.update(Float64(i * i))
    for j in range(len(cdf)):
        var height, mass = cdf.point(j)
        print(height, mass)
