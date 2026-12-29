from datastructures import big_factorial, double_factorial


def main() raises:
    print(big_factorial(30))
    print(double_factorial(31))
    print(big_factorial(1000, max_bits=8530).bit_length())
