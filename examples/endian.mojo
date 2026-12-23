"""A big-endian payload length and little-endian event counter."""
from datastructures import load_integer, store_integer


def main() raises:
    var record: List[UInt8] = [0, 3, 41, 0, 0]
    var length = Int(load_integer[.uint16, .big](record))
    if length != len(record) - 2 or length != 3:
        raise Error("Unexpected record length")
    var count = load_integer[.uint32, .little, bits=24](record, 2)
    store_integer[.uint32, .little, bits=24](record, count + 1, 2)
    print(record)
