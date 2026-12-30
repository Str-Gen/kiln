from datastructures import BigRational, EngelExpansion


def main() raises:
    var x = EngelExpansion(BigRational(7, 12))
    for digit in x.digits():
        print(digit)
    print(x.prefix(1), x.prefix(), x.is_exact())
    var short = EngelExpansion(2.75, max_terms=2)
    print(short.prefix(), short.is_exact())
