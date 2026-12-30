"""Keep common batch sizes and release storage after a large batch."""
from datastructures import AlignedScratch, ScratchGrowth


def main() raises:
    var row = AlignedScratch[Int, 64](0)
    for count in [5, 3, 200, 7]:
        row.reserve[ScratchGrowth.exact](count)
        row.extend(count, init_with=lambda i: i + 1)
        print(len(row), row.span()[count - 1])
        row.reset(retain_limit=32)
        print("retained", row.capacity())
