"""Locate every complete run of digits without copying the input."""
from datastructures import ByteBetween, byte_repeat, parse_matches


def main() raises:
    var number = byte_repeat(ByteBetween(48, 57), minimum=1)
    for hit in parse_matches(number, "12px by 8px"):
        print(hit)
