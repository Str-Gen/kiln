"""Count active and inactive flags before a record boundary."""
from datastructures import BitRank, DynamicBitSet


def main() raises:
    var flags = DynamicBitSet(530)
    for position in [0, 63, 64, 511, 512, 529]:
        flags.set(position)
    var rank = BitRank(flags^)
    print("first 512", rank.rank(512), rank.rank(512, False))
    print("final 18", rank.count() - rank.rank(512))
