"""Mutate a span in blocks, including the final short block."""
from std.collections import MutSpan
from datastructures import chunks


def main() raises:
    var values: List[Int] = [1, 2, 3, 4, 5]
    for part in chunks(MutSpan(values), 2):
        part[0] *= 10
    print(values)
