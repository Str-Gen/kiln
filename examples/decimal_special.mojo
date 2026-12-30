"""Round-trip a signed zero and a diagnostic missing observation."""

from datastructures import ExtendedDecimal64


def main() raises:
    var amount = ExtendedDecimal64.parse("-0.00")
    var missing = ExtendedDecimal64.nan(404)
    print(amount, missing)
    debug_assert(amount.is_negative() and missing.payload().value() == 404)
