from datastructures import DivisionRounding, rounded_product_div_rem


def main() raises:
    # Scale a full signed word by 7/8 and keep the exact adjustment.
    var q, r = rounded_product_div_rem(
        Int128.max, Int128(7), Int128(8), DivisionRounding.nearest_even
    )
    print(q, r)
