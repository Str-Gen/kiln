from datastructures import BigRational, LurothExpansion


def main() raises:
    var x = LurothExpansion(BigRational(2, 5), max_terms=4)
    for digit in x.digits():
        print(digit)
    var lo, hi = x.cylinder(4)
    print(lo, hi, x.is_exact())
