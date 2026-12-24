"""Shared deterministic conversion inputs and consumed result positions."""

from std.benchmark import keep
from value_inputs import step


def integers(n: Int, mode: Int) -> List[Int32]:
    var a = List[Int32](capacity=n)
    var s = UInt64(437)
    for _ in range(n):
        s = step(s)
        a.append(Int32((s >> 25) & 65535))
    if mode == 1:
        a[0] = 65536
    elif mode == 2:
        a[n // 2] = 65536
    elif mode == 3:
        a[n - 1] = 65536
    return a^


def samples[d: DType](n: Int) -> List[Scalar[d]]:
    var v = List[Scalar[d]](capacity=n)
    var s = UInt64(437)
    for _ in range(n):
        s = step(s)
        v.append(Scalar[d](Int32((s >> 32) & 65535) - 32768) / 8)
    return v^


def fields[d: DType, bits: Int](n: Int) -> List[Scalar[d]]:
    var v = List[Scalar[d]](capacity=n)
    var s = UInt64(437)
    for _ in range(n):
        s = step(s)
        var x = Int64(s) >> Int64(64 - bits)
        v.append(Scalar[d](x))
    return v^


def score[d: DType](v: List[Scalar[d]]) -> UInt64:
    keep(v)
    var n = len(v)
    return (
        UInt64(n) + UInt64(v[0]) + 3 * UInt64(v[n // 2]) + 11 * UInt64(v[n - 1])
    )
