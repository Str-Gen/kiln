"""Increase a wide count and clamp at the unsigned ceiling."""
from datastructures import saturating_add, saturating_multiply


def main():
    var count = UInt128.max - 5
    print(saturating_add(count, UInt128(10)) == UInt128.max)
    print(saturating_multiply(Int128.min, Int128(-1)) == Int128.max)
