from datastructures import checked_multiply_add


def main() raises:
    # The intermediate product is 2^127. Its offset brings it into range.
    print(checked_multiply_add(Int128.min, Int128(-1), Int128(-1)))
