"""Prefixes over unaligned byte spans with prepared grammar nodes."""
from std.benchmark import keep
from std.testing import assert_equal
from std.collections import ImmSpan
from datastructures import (
    ByteParser,
    ByteLiteral,
    ByteBetween,
    ByteClass,
    parse_prefix,
    byte_then,
    byte_first,
    byte_repeat,
)
from value_timing import header, measure


def _time[
    P: ByteParser
](mode: Int, n: Int, width: Int, parser: P, data: ImmSpan[UInt8, _]) raises:
    assert_equal(parse_prefix(parser, data).offset, len(data))

    def run() raises {parser, data} -> UInt64:
        keep(data)
        var r = parse_prefix(parser, data)
        keep(r)
        return UInt64(r.offset)

    for j in range(-2, 7):
        measure(mode, n, width, j, run)


def _run(n: Int) raises:
    var input = String("!") + "ab7" * n
    var data = input.as_bytes()[1:]
    comptime for i in range(5):
        comptime w = (1, 8, 16, 32, 64)[i]
        var whole = ByteLiteral[w](data)
        _time(0, n, w, whole, data)
        var run = byte_repeat[w](ByteBetween(48, 122))
        _time(2, n, w, run, data)
        var set = byte_repeat[w](ByteClass("ab7"))
        _time(3, n, w, set, data)
    var first = byte_first(ByteLiteral("b"), ByteClass("a"))
    var token = byte_then(
        byte_then(first^, ByteLiteral("b")), ByteBetween(48, 57)
    )
    var grammar = byte_repeat(token^, minimum=1)
    _time(1, n, 1, grammar, data)


def main() raises:
    header()
    for n in [7, 65, 257, 1027]:
        _run(n)
