from datastructures import BigInt


def main():
    var x = BigInt(Int.max)
    var y = x + x + BigInt(2)
    print(y, "bits", y.bit_length())
    print("difference", y - x)
