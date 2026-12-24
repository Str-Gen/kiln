"""Consume every yielded byte or a prefix of exactly three if available."""

from std.benchmark import keep
from std.iter import Iterator, StopIteration


def consume[
    I: Iterator, //, prefix: Bool = False
](var it: I) -> UInt64 where conforms_to(I.Element, Deinitable):
    comptime assert I.Element == UInt8
    var score = UInt64(3)
    var left = 3
    try:
        while True:
            var x = next(it)
            score = 257 * score + UInt64(rebind[UInt8](x)) + 1
            comptime if prefix:
                left -= 1
                if not left:
                    break
    except StopIteration:
        pass
    return score


def score[d: DType](values: List[Scalar[d]]) -> UInt64:
    keep(values)
    var n = len(values)
    var result = UInt64(n + 1)
    if n:
        result += (
            UInt64(values[0])
            + 257 * UInt64(values[n // 2])
            + 65537 * UInt64(values[n - 1])
        )
    return result
