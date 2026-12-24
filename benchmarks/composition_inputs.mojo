"""Inputs and compile-time operations for the range composition panels."""

from datastructures import (
    LaneTransform,
    LaneMonoid,
    LanePairTransform,
    LanePairPredicate,
)


def corpus(n: Int, g: Int, offset: Int) -> List[UInt8]:
    var a = List[UInt8](length=offset + n + 1, fill=238)
    var s = UInt64(617)
    for i in range(n):
        s = 6364136223846793005 * s + 1442695040888963407
        var v = UInt8(7)
        if g == 1:
            v = UInt8(i % 251)
        elif g == 2:
            v = UInt8(250 - i % 251)
        elif g == 3:
            v = UInt8(i % 2)
        elif g == 4:
            v = UInt8(s >> 56)
        elif g == 5:
            v = UInt8(s >> 62)
        elif g == 6:
            v = UInt8(i // 8 % 19)
        elif g == 7:
            v = UInt8(i // 65 % 3)
        elif g == 8:
            v = 255 if i % 127 == 64 else 0
        elif g == 9:
            v = 0 if i % 23 < 11 else UInt8(s >> 56)
        a[offset + i] = v
    return a^


@fieldwise_init
struct Project[tag: Bool = False](Copyable, LaneTransform):
    comptime Input = DType.uint8
    comptime Output = DType.int

    def apply[w: Int](self, x: SIMD[.uint8, w]) -> SIMD[.int, w]:
        comptime if Self.tag:
            return (x & 3).eq(1).select(x, SIMD[.uint8, w](0)).cast[.int]()
        else:
            return x.cast[.int]() * 3 + 7


struct Latest(LaneMonoid):
    """Rightmost nonzero entry."""

    comptime Value = Int
    comptime dtype = DType.int

    @staticmethod
    def identity() -> Int:
        return 0

    @staticmethod
    def combine(a: Int, b: Int) -> Int:
        return a if b == 0 else b

    @staticmethod
    def combine_lanes[
        w: Int
    ](a: SIMD[.int, w], b: SIMD[.int, w]) -> SIMD[.int, w]:
        return b.eq(0).select(a, b)


@fieldwise_init
struct WithIndex(Copyable, LanePairTransform):
    comptime Left = DType.int
    comptime Right = DType.uint8
    comptime Output = DType.uint8

    def apply[
        w: Int
    ](self, i: SIMD[.int, w], x: SIMD[.uint8, w]) -> SIMD[.uint8, w]:
        return x ^ i.cast[.uint8]()


@fieldwise_init
struct Rise(Copyable, LanePairPredicate):
    comptime dtype = DType.uint8

    def matches[
        w: Int
    ](self, a: SIMD[.uint8, w], b: SIMD[.uint8, w]) -> SIMD[.bool, w]:
        return b.gt(a)
