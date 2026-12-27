"""Time numeric host parsing and bounded writing with prebuilt inputs."""
from std.benchmark import keep
from std.collections import Array, Span
from datastructures import IPv4Address, IPv6Address
from value_timing import header, measure


def octets(s: Int) -> SIMD[.uint8, 16]:
    var b = SIMD[.uint8, 16](0)
    var u = UInt64(20261227 + s)
    for j in range(16):
        u = u * 6364136223846793005 + 1442695040888963407
        if s % 3 == 0 or (s >> (j // 2)) & 1:
            b[j] = UInt8(u >> 32)
    if s % 5 == 0:
        for j in range(10):
            b[j] = 0
        b[10] = 255
        b[11] = 255
    return b


def _case(n: Int) raises:
    var a = List[IPv4Address]()
    var b = List[IPv6Address]()
    var u = List[String]()
    var v = List[String]()
    for s in range(n):
        var x = IPv4Address(
            UInt32(
                (
                    UInt64(20261227 + s) * 6364136223846793005
                    + 1442695040888963407
                )
                >> 32
            )
        )
        var y = IPv6Address(octets(s))
        a.append(x)
        b.append(y)
        u.append(String(x))
        v.append(String(y))

    def parse4() raises {u} -> UInt64:
        var total = UInt64(0)
        for text in u:
            var y = IPv4Address.parse(text)
            keep(y)
            total += UInt64(y.value)
        return total

    def write4() raises {a} -> UInt64:
        var total = UInt64(0)
        var dst = Array[UInt8, 64](fill=0)
        for x in a:
            total += UInt64(x.format_to(Span(dst)))
            keep(dst)
        return total

    def parse6() raises {v} -> UInt64:
        var total = UInt64(0)
        for text in v:
            var y = IPv6Address.parse(text)
            keep(y)
            total += UInt64(y.octets()[15])
        return total

    def write6() raises {b} -> UInt64:
        var total = UInt64(0)
        var dst = Array[UInt8, 64](fill=0)
        for x in b:
            total += UInt64(x.format_to(Span(dst)))
            keep(dst)
        return total

    for j in range(-2, 7):
        measure(0, n, 1, j, parse4)
        measure(1, n, 1, j, write4)
        measure(2, n, 1, j, parse6)
        measure(3, n, 1, j, write6)


def main() raises:
    header()
    for n in [1, 17, 257, 4096, 65539]:
        _case(n)
