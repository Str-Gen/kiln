"""A fixed buffer requires an exact alignment meeting the element requirement."""
from datastructures import AlignedBuffer


def main() raises:
    var row = AlignedBuffer[UInt64, 2](5, init_with=lambda i: UInt64(i))
    print(len(row))
