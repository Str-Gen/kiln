from datastructures import Decimal64


def main() raises:
    var value = Decimal64.parse("123.4500e-3")
    print(value)
    print(value.coefficient(), value.exponent())
