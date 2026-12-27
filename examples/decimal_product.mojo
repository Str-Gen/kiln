from datastructures import Decimal64


def main() raises:
    var price = Decimal64.parse("19.95")
    print(price * Decimal64(3))
