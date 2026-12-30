"""Reject an invalid intersection width for aliased empty operands."""
from datastructures import DynamicBitSet


def main() raises:
    var bits = DynamicBitSet()
    print(bits.intersects[3](bits))
