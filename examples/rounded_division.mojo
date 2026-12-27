"""Choose the nearest even quotient and keep the exact residual."""
from datastructures import DivisionRounding, rounded_div_rem


def main() raises:
    var q, r = rounded_div_rem(
        Int128(-7), Int128(2), DivisionRounding.nearest_even
    )
    print(Int(q), Int(r))
    var u, t = rounded_div_rem(
        UInt128(7), UInt128(2), DivisionRounding.nearest_even
    )
    print(UInt(u), t.negative, UInt(t.magnitude))
