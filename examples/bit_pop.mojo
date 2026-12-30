"""Undo the last flag and inspect its value."""

from datastructures import DynamicBitSet


def main() raises:
    var flags = DynamicBitSet(64, True)
    flags.push_back(False)
    print(flags.pop_back())
    print(flags.pop_back())
    print(len(flags), flags.count())
