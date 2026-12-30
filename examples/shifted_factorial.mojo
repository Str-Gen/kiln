from datastructures import BigInt, falling_factorial, rising_factorial


def main() raises:
    print(rising_factorial(-5, 3))
    print(falling_factorial(10, 4))
    var base = BigInt(1) << 100
    print(rising_factorial(base, 3))
