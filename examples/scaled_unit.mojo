from datastructures import SI, ScaledUnit


def main() raises:
    var kilometres = ScaledUnit[SI.Length](1000)
    var miles = ScaledUnit[SI.Length](1609.344)
    var length = miles.quantity(5)
    print("kilometres", kilometres.reading(length))
    print("miles", kilometres.convert(10, miles))
