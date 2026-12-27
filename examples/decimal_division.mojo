from datastructures import Decimal64


def main() raises:
    var third = Decimal64(1) / Decimal64(3)
    print(third, third.quantize(-4))
