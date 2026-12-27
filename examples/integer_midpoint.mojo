"""The first endpoint resolves half-unit ties."""
from datastructures import integer_midpoint


def main():
    print(Int(integer_midpoint(Int128.min, Int128.max)))
    print(Int(integer_midpoint(Int128.max, Int128.min)))
