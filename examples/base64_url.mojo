"""Use the URL-safe alphabet at compile time."""
from std.collections import ImmSpan, MutSpan
from datastructures import Base64Encoder, Base64Decoder, Base64Alphabet


def main() raises:
    var input: List[UInt8] = [251, 255]
    var wire = List[UInt8](length=4, fill=0)
    var encoder = Base64Encoder[Base64Alphabet.url]()
    _ = encoder.feed(ImmSpan(input), MutSpan(wire))
    _ = encoder.finish(MutSpan(wire))
    print(String(from_utf8=ImmSpan(wire)))
    var decoder = Base64Decoder[Base64Alphabet.url]()
    var data = List[UInt8](length=2, fill=0)
    _ = decoder.feed(ImmSpan(wire), MutSpan(data))
    _ = decoder.finish(MutSpan(data))
    print(data)
