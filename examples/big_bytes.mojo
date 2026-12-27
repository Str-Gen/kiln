from datastructures import BigInt
from std.collections import Span


def main():
    var data: List[UInt8] = [1, 2, 3, 4, 5, 6, 7, 8, 9]
    var n = BigInt.from_magnitude(Span(data))
    print(n)
    print(n.magnitude_bytes(big_endian=False))
