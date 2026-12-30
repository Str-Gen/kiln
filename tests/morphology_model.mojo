"""Direct clipped neighborhoods with transposed support for dilation."""

from std.collections import ImmSpan
from datastructures import GrayView


def pixels(w: Int, h: Int) -> List[UInt8]:
    var a = List[UInt8]()
    for i in range(w * h):
        a.append(UInt8((i * 71 + i * i * 13 + 23) % 256))
    return a^


def extreme[
    maximum: Bool
](a: List[UInt8], w: Int, h: Int, k: Int, l: Int) -> List[UInt8]:
    var result = List[UInt8]()
    var left = k - 1 - k // 2 if maximum else k // 2
    var top = l - 1 - l // 2 if maximum else l // 2
    for y in range(h):
        for x in range(w):
            var v = a[y * w + x]
            for j in range(max(0, y - top), min(h, y + l - top)):
                for i in range(max(0, x - left), min(w, x + k - left)):
                    comptime if maximum:
                        v = max(v, a[j * w + i])
                    else:
                        v = min(v, a[j * w + i])
            result.append(v)
    return result^


def padded(a: List[UInt8], w: Int, h: Int) -> List[UInt8]:
    var buf = List[UInt8](length=(w + 5) * h, fill=211)
    for y in range(h):
        for x in range(w):
            buf[(h - 1 - y) * (w + 5) + 2 + x] = a[y * w + x]
    return buf^


def view(a: List[UInt8], w: Int, h: Int) raises -> GrayView[origin_of(a[0])]:
    return GrayView(
        ImmSpan(a), w, h, offset=(h - 1) * (w + 5) + 2, stride=-(w + 5)
    )
