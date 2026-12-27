from datastructures import Decimal64


def main() raises:
    var low = Decimal64.parse("10.125")
    var high = Decimal64.parse("10.135")
    print(low.quantize(-2), high.quantize(-2))
