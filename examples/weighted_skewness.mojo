from datastructures import WeightedShape


def main() raises:
    var a = WeightedShape()
    a.update(0, 8)
    a.update(1, 2)
    print(a.stats().mean(), a.skewness())
