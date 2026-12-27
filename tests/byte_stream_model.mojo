"""Whole-buffer newline model for chunked byte devices."""
from std.collections import ImmSpan
from datastructures import LineEnding


def model(
    data: ImmSpan[UInt8, _], ending: LineEnding
) -> Tuple[List[UInt8], Int, Int, Int]:
    var lf = 0
    var cr = 0
    var pair = 0
    var output = List[UInt8]()
    var i = 0
    while i < len(data):
        var c = data[i]
        i += 1
        if c == 13 and i < len(data) and data[i] == 10:
            pair += 1
            i += 1
        elif c == 13:
            cr += 1
        elif c == 10:
            lf += 1
        else:
            output.append(c)
            continue
        if ending != LineEnding.lf:
            output.append(13)
        if ending != LineEnding.cr:
            output.append(10)
    return output^, lf, cr, pair


def sample(var code: Int, n: Int) -> List[UInt8]:
    var data = List[UInt8]()
    for _ in range(n):
        var k = code % 3
        data.append(UInt8(10 if k == 0 else 13 if k == 1 else 65))
        code //= 3
    return data^


def shifted() -> List[UInt8]:
    var data: List[UInt8] = [13]
    for i in range(281):
        if i % 31 == 30:
            data.append(13)
        elif i % 31 == 0 or i % 13 == 0:
            data.append(10)
        else:
            data.append(UInt8(i))
    data.append(13)
    data.append(10)
    return data^
