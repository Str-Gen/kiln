"""Scalar model for LF-delimited, arbitrary byte streams."""
from std.collections import ImmSpan
from datastructures import LineEnding, LineRecord


def sample(var bits: Int, n: Int) -> List[UInt8]:
    var out = List[UInt8](capacity=n + 2)
    out.append(250)
    for _ in range(n):
        var c = bits % 4
        out.append(
            UInt8(10 if c == 0 else (13 if c == 1 else (0 if c == 2 else 255)))
        )
        bits //= 4
    out.append(251)
    return out^


def split(x: ImmSpan[UInt8, _]) -> List[LineRecord]:
    var result = List[LineRecord]()
    var start = 0
    var line = List[UInt8]()
    for i in range(len(x)):
        if x[i] == 10:
            result.append(LineRecord(start, line^, LineEnding.lf))
            start = i + 1
            line = List[UInt8]()
        else:
            line.append(x[i])
    if len(line):
        result.append(LineRecord(start, line^, LineEnding.eof))
    return result^
