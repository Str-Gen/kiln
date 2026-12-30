"""Exact multiply-add and rounded product division on reused word arrays."""

from std.benchmark import keep
from std.memory import bitcast
from std.os import abort
from datastructures import (
    DivisionRounding,
    checked_multiply_add,
    rounded_product_div_rem,
)
from timing import header, measure


def _word(mut s: UInt64) -> UInt128:
    s = s * 6364136223846793005 + 1442695040888963407
    var upper = UInt128(s) << 64
    s = s * 6364136223846793005 + 1442695040888963407
    return upper | UInt128(s)


def _sums[d: DType, cancel: Bool = False](name: StringSpan, n: Int):
    var s = UInt64(20261230)
    var a = List[Scalar[d]](capacity=n + 1)
    var b = List[Scalar[d]](capacity=n + 1)
    var c = List[Scalar[d]](capacity=n + 1)
    for i in range(n + 1):
        var x = _word(s)
        var y = _word(s)
        var z = _word(s)
        comptime if cancel:
            x = (x >> 2) | (UInt128(1) << 126)
            y = 2
            z = UInt128(0) - x
        else:
            x >>= 66
            y >>= 64
            z >>= 2
            comptime if d == DType.int128:
                if i % 2:
                    x = UInt128(0) - x
        a.append(bitcast[d](x))
        b.append(bitcast[d](y))
        c.append(bitcast[d](z))
    comptime for w in [1, 2, 4, 8]:

        def one(iteration: Int) {imm a, imm b, imm c, imm n} -> Int:
            var h = Int(0)
            var j = 1
            try:
                # The leading word is padding. Every full load ends at n or earlier.
                while j + w <= n + 1:
                    var v = checked_multiply_add(
                        a.unsafe_ptr().unsafe_load[width=w](j),
                        b.unsafe_ptr().unsafe_load[width=w](j),
                        c.unsafe_ptr().unsafe_load[width=w](j),
                    )
                    keep(v)
                    comptime for k in range(w):
                        h += Int(v[k] & 65535)
                    j += w
                while j <= n:
                    var t = checked_multiply_add(a[j], b[j], c[j])
                    keep(t)
                    h += Int(t & 65535)
                    j += 1
                return h
            except:
                abort("unexpected overflow")

        measure(name, n, String("w", w), max(2, 32768 // n), one)


def _quotients[d: DType, kind: Int](name: StringSpan, n: Int):
    var s = UInt64(20261230)
    var a = List[Scalar[d]](capacity=n)
    var b = List[Scalar[d]](capacity=n)
    var c = List[Scalar[d]](capacity=n)
    for _ in range(n):
        var x = _word(s)
        var y = _word(s)
        var z = _word(s)
        comptime if kind == 0:
            x >>= 66
            y >>= 66
            z = (z >> 65) | 1
        elif kind == 1:
            y >>= 65
            z = (z >> 65) | (UInt128(1) << 63)
        elif kind == 2:
            y >>= 49
            z = UInt128(1) << 80
        else:
            y >>= 2
            z = (z >> 2) | (UInt128(1) << 126)
        a.append(bitcast[d](x))
        b.append(bitcast[d](y))
        c.append(bitcast[d](z))

    def one(iteration: Int) {imm a, imm b, imm c, imm n} -> Int:
        var h = Int(0)
        try:
            for j in range(n):
                comptime if d == DType.int128:
                    var q, r = rounded_product_div_rem(
                        Int128(a[j]),
                        Int128(b[j]),
                        Int128(c[j]),
                        DivisionRounding.nearest_even,
                    )
                    keep(q)
                    keep(r)
                    h += Int((q ^ r) & 65535)
                else:
                    var u, v = rounded_product_div_rem(
                        UInt128(a[j]),
                        UInt128(b[j]),
                        UInt128(c[j]),
                        DivisionRounding.nearest_even,
                    )
                    keep(u)
                    keep(v)
                    h += Int((u ^ v.wrapped()) & 65535)
            return h
        except:
            abort("unexpected quotient failure")

    measure(name, n, "kiln", max(2, 8192 // n), one)


def main():
    header()
    for n in [17, 4099]:
        _sums[.int128]("signed", n)
        _sums[.uint128]("unsigned", n)
        _sums[.int128, True]("cancel", n)
        _quotients[.uint128, 0]("short", n)
        _quotients[.uint128, 1]("divisor64", n)
        _quotients[.uint128, 2]("power", n)
        _quotients[.uint128, 3]("full", n)
        _quotients[.int128, 3]("mixed", n)
