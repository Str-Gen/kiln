"""Store a signed 128-bit field after a one-byte tag."""
from datastructures import store_integer, load_integer


def main() raises:
    var bytes = List[UInt8](length=17, fill=0)
    bytes[0] = 1
    store_integer[.int128, .big](bytes, Int128(-1234), 1)
    print(Int(load_integer[.int128, .big](bytes, 1)))
