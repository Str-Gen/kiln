"""Plan a header followed by aligned lanes and a short footer."""
from datastructures import AlignedLayout, checked_layout


def main() raises:
    var layout = AlignedLayout()
    var header = layout.append[UInt8](3)
    var samples = layout.append[Float32, 32](8)
    var flags = layout.append[UInt16]()
    print(header, samples, flags)
    print(layout.alignment(), layout.stride(), layout.byte_size(2))
    var row = checked_layout[Float32, 32](8)
    print(len(row.as_byte_layout()))
