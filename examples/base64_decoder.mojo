"""Decode a canonical message through a single-byte buffer."""
from std.collections import MutSpan, ImmSpan
from datastructures import Base64Decoder


def main() raises:
    var decoder = Base64Decoder()
    var text = String("SGVsbG8=")
    var input = text.as_bytes()
    var dst = List[UInt8](length=1, fill=0)
    var output = List[UInt8]()
    var pos = 0
    while pos < len(input):
        var got = decoder.feed(input[pos:], MutSpan(dst))
        pos += got.read
        output.extend(ImmSpan(dst)[: got.written])
    while not decoder.closed():
        var size = decoder.finish(MutSpan(dst))
        output.extend(ImmSpan(dst)[:size])
    print(String(from_utf8=ImmSpan(output)))
