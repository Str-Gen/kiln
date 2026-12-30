"""Compare quoted amounts numerically and break ties by precision."""

from datastructures import ExtendedDecimal64 as D


def main() raises:
    var price = D.parse("1.20")
    var coarse = D.parse("1.2")
    print(price.numeric_compare(coarse).value(), price.total_compare(coarse))
    debug_assert(price.total_compare(coarse) < 0)
    debug_assert(not price.numeric_compare(D.nan()))
