"""Split a shifted row into complete boundary groups and scalar ends."""
from datastructures import AlignedBuffer, alignment_window, typed_alignment


def main() raises:
    comptime a = typed_alignment[UInt32, 32]()
    var row = AlignedBuffer[UInt32, a](28, init_with=lambda i: UInt32(i))
    var values = row.span()[1:]
    var split = alignment_window[a](values)
    var groups = values[split.prefix : split.prefix + split.body]
    print(split.prefix, len(groups), split.suffix)
