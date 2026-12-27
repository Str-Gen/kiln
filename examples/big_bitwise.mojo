from datastructures import BigInt


def main() raises:
    var high = BigInt(1) << 95
    var mask = high - BigInt(1)
    var flags = high | BigInt(7)
    print("low field", flags & mask)
    print("upper field", flags & (~mask))
