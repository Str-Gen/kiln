"""Keep the sign before any zero padding."""
from datastructures import integer_field


def main() raises:
    print(
        integer_field(Int32(-42), base=16, width=6, zero_pad=True, upper=True)
    )
