from datastructures import Decimal64


def main() raises:
    var x = Decimal64.parse("1.000000000000001")
    var y = Decimal64.parse("0.999999999999999")
    print(x * y - Decimal64(1))
    print(x.fma(y, Decimal64(-1)))
