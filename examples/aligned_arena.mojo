from datastructures import AlignedArena


def main() raises:
    var bytes = AlignedArena[64](128)
    var header = bytes.reserve(5, 1)
    var mark = len(bytes)
    var payload = bytes.reserve(19, 16)
    bytes.span()[payload] = 23
    print(header, payload, len(bytes))
    bytes.rewind(mark)
    print(bytes.remaining())
