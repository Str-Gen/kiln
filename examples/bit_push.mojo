"""Append individual flags across a packed word boundary."""

from datastructures import DynamicBitSet


def main() raises:
    var flags = DynamicBitSet(63)
    flags.push_back(True)
    flags.push_back(True)
    flags.push_back(False)
    print(len(flags), flags.set_bits())
