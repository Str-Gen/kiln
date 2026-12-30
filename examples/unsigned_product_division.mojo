from datastructures import DivisionRounding, rounded_product_div_rem


def main() raises:
    # Reserve enough whole units for two thirds of a budget.
    var q, r = rounded_product_div_rem(
        UInt128.max - 1, UInt128(2), UInt128(3), DivisionRounding.up
    )
    print(q, "excess numerator", r.magnitude)
