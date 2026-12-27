from datastructures import BigInt


def main():
    var factorial = BigInt(1)
    for k in range(2, 101):
        factorial = factorial * BigInt(k)
    print("100!", factorial)
