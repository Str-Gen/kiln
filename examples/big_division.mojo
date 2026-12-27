from datastructures import BigInt


def main() raises:
    var items = BigInt.parse("100000000000000000000000000007")
    var boxes, remaining = items.div_rem(BigInt(17))
    print("full boxes", boxes, "remaining", remaining)
    print("negative floor", BigInt(-17) // BigInt(5))
