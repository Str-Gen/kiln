from datastructures import Decimal64


def main() raises:
    var price = Decimal64(1250, -2)
    var discount = Decimal64(75, -2)
    print(price, " less ", discount, " is ", price - discount)
