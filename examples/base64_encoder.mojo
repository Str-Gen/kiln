"""Encode two pieces into an existing byte window."""
from std.collections import MutSpan
from datastructures import Base64Encoder


def main() raises:
    var stream = Base64Encoder()
    var buf = List[UInt8](length=8, fill=0)
    var a = stream.feed("hel".as_bytes(), MutSpan(buf))
    var b = stream.feed("lo".as_bytes(), MutSpan(buf)[a.written :])
    var n = a.written + b.written
    n += stream.finish(MutSpan(buf)[n:])
    print(String(from_utf8=MutSpan(buf)[:n]))
