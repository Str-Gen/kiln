"""Consume every yielded range or a prefix of exactly three if available."""

from std.benchmark import keep
from std.iter import Iterator, StopIteration
from datastructures import ByteRange


def offsets[
    I: Iterator, //, prefix: Bool = False
](var it: I) -> UInt64 where conforms_to(I.Element, Deinitable):
    comptime assert I.Element == ByteRange
    var score = UInt64(3)
    var left = 3
    try:
        while True:
            var piece = next(it)
            var r = rebind[ByteRange](piece)
            score = score * 257 + UInt64(r.start) * 65537 + UInt64(r.stop) + 1
            comptime if prefix:
                left -= 1
                if not left:
                    break
    except StopIteration:
        pass
    return score


def bytes_consumed(b: List[UInt8]) -> UInt64:
    keep(b)
    var n = len(b)
    var result = UInt64(n + 1)
    if n:
        result += (
            UInt64(b[0]) + 257 * UInt64(b[n // 2]) + 65537 * UInt64(b[n - 1])
        )
    return result
