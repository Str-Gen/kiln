"""Pack signed samples, inspect their wire bytes and read a complete block."""

from datastructures import load_integers, store_integers, RecordCursor


def main() raises:
    var samples: List[Int64] = [-1, 0, 200, 65536, -4000000000]
    var wire = List[UInt8](length=1 + len(samples) * 5, fill=0)
    wire[0] = UInt8(len(samples))
    store_integers[.int64, .big, 4, bits=40](wire, samples, 1)
    print(wire[1:6])
    print(load_integers[.int64, .big, 4, bits=40](wire[1:]))
    var cursor = RecordCursor(1)
    print(cursor.read_many[.int64, .big, 4, bits=40](wire, Int(wire[0])))
    print(cursor.position())
