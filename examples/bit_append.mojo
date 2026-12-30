"""Keep a three-bit header when appending two packed fields."""

from datastructures import BitOrder, DynamicBitSet


def main() raises:
    var packet = DynamicBitSet(3, True)
    var words: List[UInt64] = [1, 1 << 63]
    packet.append_blocks[4](words, BitOrder.msb_first)
    print(len(packet), packet.set_bits())
