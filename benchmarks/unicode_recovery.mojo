"""Time bounded Nowide-policy decoding and encoding with reused storage."""
from std.benchmark import keep
from std.collections import Span
from datastructures import utf8_to_utf32, utf32_to_utf8, UnicodePolicy
from value_timing import header, measure


def _case[w: Int](n: Int, kind: Int) raises:
    var a = List[UInt8](capacity=n)
    var b = List[UInt32](capacity=n)
    var u = UInt64(20261227)
    for i in range(n):
        u = u * 6364136223846793005 + 1442695040888963407
        var ascii = kind == 0 or (kind == 1 and i % 23 != 0)
        a.append(UInt8((u >> 32) % UInt64(128 if ascii else 256)))
        b.append(UInt32(u % UInt64(128 if ascii else 0x130000)))
    var x = List[UInt32](length=n, fill=0)
    var y = List[UInt8](length=n * 4, fill=0)

    def decode() raises {a, mut x, n} -> UInt64:
        _ = utf8_to_utf32[w](a, Span(x), 0, UnicodePolicy.nowide)
        keep(x)
        return UInt64(x[0]) + UInt64(x[n // 2])

    def encode() raises {b, mut y, n} -> UInt64:
        _ = utf32_to_utf8[w](b, Span(y), 0, UnicodePolicy.nowide)
        keep(y)
        return UInt64(y[0]) + UInt64(y[n // 2])

    for j in range(-2, 7):
        measure(2 * kind, n, w, j, decode)
        measure(2 * kind + 1, n, w, j, encode)


def main() raises:
    header()
    for n in [1, 17, 257, 4096, 65539]:
        for kind in range(3):
            comptime for w in [1, 4, 8, 16]:
                _case[w](n, kind)
