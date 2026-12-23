"""Import two numeric blocks and export with the opposite bit order."""
from datastructures import BitOrder, DynamicBitSet


def main() raises:
    var blocks: List[UInt64] = [0x8000000000000001, 0x4000000000000000]
    var flags = DynamicBitSet.from_blocks(66, blocks, BitOrder.msb_first)
    print(flags.set_bits())
    print(flags.to_blocks(BitOrder.lsb_first))
