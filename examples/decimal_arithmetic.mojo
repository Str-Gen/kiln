"""Keep a diagnostic across a missing price and distinguish invalid division."""

from datastructures import ExtendedDecimal64 as D


def main() raises:
    var price = D.parse("12.50")
    var zero = D.parse("-0.00")
    var missing = D.nan(404, signaling=True)
    print(price / zero, zero / zero, price.fma(missing, zero))
    debug_assert((price / zero).is_infinite())
    debug_assert((zero / zero).is_nan())
