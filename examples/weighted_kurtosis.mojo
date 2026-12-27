from datastructures import WeightedShape


def main() raises:
    var a = WeightedShape()
    var b = WeightedShape()
    a.update(-1, 1)
    b.update(1, 1)
    a.merge(b)
    print(a.central_moment[4](), a.excess_kurtosis())
