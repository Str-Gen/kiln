"""Inspect the exact fraction underlying the nearest binary64 value."""
from datastructures import BigRational


def main() raises:
    var tenth = BigRational(1, 10)
    var stored = BigRational.from_float64(tenth.to_float64())
    print(stored, stored - tenth)
