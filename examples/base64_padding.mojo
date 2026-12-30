"""Omit padding in a URL-safe field and decode its final two symbols."""
from std.collections import ImmSpan, MutSpan
from datastructures import Base64Encoder, Base64Decoder, Base64Alphabet


def main() raises:
    var encoder = Base64Encoder[Base64Alphabet.url, padded=False]()
    var wire = List[UInt8](length=2, fill=0)
    _ = encoder.feed("x".as_bytes(), MutSpan(wire))
    _ = encoder.finish(MutSpan(wire))
    var decoder = Base64Decoder[Base64Alphabet.url, allow_unpadded=True]()
    var data = List[UInt8](length=1, fill=0)
    _ = decoder.feed(ImmSpan(wire), MutSpan(data))
    _ = decoder.finish(MutSpan(data))
    print(String(from_utf8=ImmSpan(wire)), String(from_utf8=ImmSpan(data)))
    var blocks = Base64Encoder[width=4]()
    var page = List[UInt8](length=16, fill=0)
    var p = blocks.feed("abcdefghijkl".as_bytes(), MutSpan(page))
    print(p.read, p.written, String(from_utf8=ImmSpan(page)))
