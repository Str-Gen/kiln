from datastructures import Decimal64


def main() raises:
    var a = Decimal64(1, -1)
    var b = Decimal64(20, -2)
    print(a + b)
    print(a + b == Decimal64(3, -1))
