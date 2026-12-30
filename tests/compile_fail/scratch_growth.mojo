"""A scratch borrow cannot cross a relocation."""
from datastructures import AlignedScratch


def main() raises:
    var row = AlignedScratch[Int](1)
    row.append(11)
    var view = row.span()
    row.reserve(8)
    print(view[0])
