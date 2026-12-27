from datastructures import BigInt


def main() raises:
    var value = BigInt(1) << 130
    print(value)
    print((-(value + BigInt(1))) >> 130)
