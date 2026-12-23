"""Reserve consecutive slots, release one group, then invert a window."""
from datastructures import DynamicBitSet


def main() raises:
    var flags = DynamicBitSet(130)
    flags.set_range(62, 130)
    flags.reset_range(66, 128)
    flags.flip_range(64, 67)
    print(flags.set_bits())
