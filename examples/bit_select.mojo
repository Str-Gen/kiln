"""Find the second free position and the final occupied position."""
from datastructures import BitRank, DynamicBitSet


def main() raises:
    var flags = DynamicBitSet(514, True)
    flags.reset(7)
    flags.reset(512)
    var index = BitRank(flags^)
    print("second free", index.select(1, False))
    print("last occupied", index.select(index.count() - 1))
    print("no third free", index.select(2, False) == len(index))
