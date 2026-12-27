from datastructures import BigInt


def main() raises:
    var n = BigInt.parse("1000000000000000000000000000000000000000123")
    var root, residual = n.sqrt_rem()
    print("root", root, "remainder", residual)
