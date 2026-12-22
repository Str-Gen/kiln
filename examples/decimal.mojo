"""Read the finite decimal at the start of a byte record."""

from datastructures import parse_decimal, format_decimal


def main() raises:
    var field = String("-12.50e+1 C")
    var (temperature, used) = parse_decimal(field.as_bytes())
    print(temperature, used)  # -125.0 9
    print(field[byte=used:])  # " C"
    print(format_decimal(temperature))  # -125
    print(format_decimal(Float64(0.00001)))  # 1e-5
