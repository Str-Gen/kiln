"""Branches with different synthesized types must be rejected."""
from datastructures import (
    ByteLiteral,
    attribute_first,
    attribute_sequence,
    byte_capture,
)


def main():
    _ = attribute_first(
        byte_capture(ByteLiteral("")),
        attribute_sequence(byte_capture(ByteLiteral(""))),
    )
