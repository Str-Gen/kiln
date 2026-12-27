from datastructures import BigInt


def main() raises:
    var number = BigInt.parse("-1FFFFFFFFFFFFFFFF", 16)
    print(number)
    print("base 36", number.to_string(36))
