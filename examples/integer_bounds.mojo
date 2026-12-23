from datastructures import checked_integer_log2, power_of_two_bounds


def main() raises:
    print(checked_integer_log2(UInt32(37)))
    var (lower, upper) = power_of_two_bounds(UInt32(37))
    print(lower, upper)
